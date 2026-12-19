/// Full-text search over projects, mindmaps and their elements (text, description,
/// assigned persons). Either across everything or restricted to one project.
module uim.mindmap.application.usecases.searchinteractor;

import std.algorithm : all, any, min, sort;
import std.array : array;
import std.string : CaseSensitive, indexOf, replace, split, strip;
import std.uni : icmp;

import uim.mindmap.application.dtos;
import uim.mindmap.application.usecases.common;
import uim.mindmap.domain;
import uim.mindmap.ports;

enum size_t maxSearchHits = 500;

final class SearchInteractor : ISearchQueries
{
    private
    {
        IMindmapRepository _maps;
        IProjectRepository _projects;
        IPersonRepository _persons;
    }

    this(IMindmapRepository maps, IProjectRepository projects, IPersonRepository persons)
    {
        _maps = maps;
        _projects = projects;
        _persons = persons;
    }

    SearchResultDto search(SearchRequest request)
    {
        SearchResultDto result;
        result.query = request.query.strip;
        result.projectId = request.projectId;
        auto limit = request.limit == 0 ? 200 : min(request.limit, maxSearchHits);

        string[string] projectNames;
        foreach (p; _projects.findAll())
            projectNames[p.id.value] = p.name;
        if (request.projectId.length)
            result.projectName = loadProjectOrThrow(_projects, request.projectId).name;

        auto terms = result.query.split;
        if (terms.length == 0)
            return result;

        string[string] personNames;
        foreach (p; _persons.findAll())
            personNames[p.id.value] = p.name;

        bool add(SearchHitDto hit)
        {
            if (result.hits.length >= limit)
            {
                result.truncated = true;
                return false;
            }
            result.hits ~= hit;
            return true;
        }

        // projects themselves (only in the global search)
        if (request.projectId.length == 0)
        {
            auto projects = _projects.findAll();
            projects.sort!((a, b) => icmp(a.name, b.name) < 0);
            foreach (p; projects)
            {
                auto f = matchFields(terms, [["name", p.name], ["description", p.description]]);
                if (f.length && !add(SearchHitDto("project", "", "", p.id.value, p.name, "", "", f,
                        snippet(f == "description" ? p.description : p.name, terms[0]))))
                    return result;
            }
        }

        auto maps = _maps.findAll();
        maps.sort!((a, b) => icmp(a.title, b.title) < 0);
        foreach (m; maps)
        {
            if (request.projectId.length && m.projectId.value != request.projectId)
                continue;
            auto pid = m.projectId.value;
            auto pname = projectNames.get(pid, null);
            if (matches(m.title, terms))
                if (!add(SearchHitDto("mindmap", m.id.value, m.title, pid, pname, "", "", "title",
                        snippet(m.title, terms[0]))))
                    return result;
            foreach (n; m.nodes)
            {
                string names;
                foreach (a; n.assignees)
                    names ~= personNames.get(a.value, "") ~ " ";
                // the root mirrors the title: only its description / persons are interesting here
                auto text = n.isRoot ? "" : n.text;
                auto f = matchFields(terms, [["text", text], ["description", n.description], ["assignee", names]]);
                if (f.length == 0)
                    continue;
                auto source = f == "description" ? n.description : f == "assignee" ? names.strip : n.text;
                if (!add(SearchHitDto("node", m.id.value, m.title, pid, pname, n.id.value, n.text, f,
                        snippet(source, terms[0]))))
                    return result;
            }
        }
        return result;
    }

private:
    static bool matches(string haystack, string[] terms) @safe
    {
        return terms.all!(t => haystack.indexOf(t, CaseSensitive.no) >= 0);
    }

    /// All terms must occur in the element (spread over its fields); returns the
    /// first field containing a term, or null if the element does not match.
    static string matchFields(string[] terms, string[2][] fields) @safe
    {
        foreach (t; terms)
            if (!fields.any!(f => f[1].indexOf(t, CaseSensitive.no) >= 0))
                return null;
        foreach (t; terms)
            foreach (f; fields)
                if (f[1].indexOf(t, CaseSensitive.no) >= 0)
                    return f[0];
        return null;
    }
}

/// Single-line excerpt of `text` around the first occurrence of `term`.
string snippet(string text, string term, size_t radius = 60) @safe
{
    auto t = text.replace("\n", " ");
    auto pos = t.indexOf(term, CaseSensitive.no);
    if (pos < 0)
        pos = 0;
    size_t start = pos > radius ? pos - radius : 0;
    size_t end = min(t.length, cast(size_t) pos + term.length + radius);
    while (start > 0 && (t[start] & 0xC0) == 0x80)
        start--;
    while (end < t.length && (t[end] & 0xC0) == 0x80)
        end++;
    return (start > 0 ? "…" : "") ~ t[start .. end] ~ (end < t.length ? "…" : "");
}

unittest
{
    import std.datetime.systime : Clock;
    import uim.mindmap.persistence.repositories;

    auto maps = new MemoryMindmapRepository;
    auto projects = new MemoryProjectRepository;
    auto persons = new MemoryPersonRepository;
    auto now = Clock.currTime;

    auto web = new Project(ProjectId.generate(), "Website", "Relaunch der Firmenseite", now);
    projects.save(web);
    auto ada = new Person(PersonId.generate(), "Ada Lovelace", "", "", now);
    persons.save(ada);

    auto m1 = new Mindmap(MindmapId.generate(), "Sitemap", now, web.id);
    auto n1 = m1.addChild(m1.root.id, "Startseite", Position(1, 1), now);
    m1.changeNodeDescription(n1.id, "Hero-Bild und Teaser für den Relaunch", now);
    m1.assignPersons(n1.id, [ada.id], now);
    maps.save(m1);
    auto m2 = new Mindmap(MindmapId.generate(), "Urlaub", now);
    m2.addChild(m2.root.id, "Startseite buchen", Position(1, 1), now);
    maps.save(m2);

    auto search = new SearchInteractor(maps, projects, persons);

    auto all = search.search(SearchRequest("startseite"));
    assert(all.hits.length == 2);

    auto scoped = search.search(SearchRequest("STARTSEITE", web.id.value));
    assert(scoped.hits.length == 1 && scoped.projectName == "Website");

    auto byDescription = search.search(SearchRequest("teaser"));
    assert(byDescription.hits.length == 1 && byDescription.hits[0].field == "description");

    auto byPerson = search.search(SearchRequest("lovelace startseite"));
    assert(byPerson.hits.length == 1 && byPerson.hits[0].nodeId == n1.id.value);

    auto project = search.search(SearchRequest("relaunch"));
    assert(project.hits[0].kind == "project" && project.hits.length == 2);

    assert(search.search(SearchRequest("  ")).hits.length == 0);
    assert(snippet("aaaa Übung bbbb", "übung", 2) == "…a Übung b…");
}
