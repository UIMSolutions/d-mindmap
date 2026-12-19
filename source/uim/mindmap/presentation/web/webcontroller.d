/// Server-side rendered pages for mindmaps, search, help and the language switch
/// (Diet templates + tabler.io + htmx).
module uim.mindmap.presentation.web.webcontroller;

import vibe.http.common : Cookie;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import vibe.http.status : HTTPStatus;

static import std.file;
import std.utf : UTFException, validate;
import vibe.textfilter.html : htmlEscape;

import uim.mindmap.application.dtos;
import uim.mindmap.application.services.mindmapexportservice : exportFileBase;
import uim.mindmap.domain.exceptions;
import uim.mindmap.ports;
import uim.mindmap.presentation.http.errorhandling : userMessage;
import uim.mindmap.presentation.i18n;
import uim.mindmap.presentation.web.pageinfo;

final class WebController
{
    private
    {
        IMindmapCommands _commands;
        IMindmapQueries _queries;
        IMindmapExportService _export;
        IMindmapImportService _import;
        IProjectUseCases _projects;
        ISearchQueries _search;
        bool _desktop;
    }

    this(IMindmapCommands commands, IMindmapQueries queries, IMindmapExportService exportService,
        IMindmapImportService importService, IProjectUseCases projects, ISearchQueries search, bool desktopMode)
    {
        _commands = commands;
        _queries = queries;
        _export = exportService;
        _import = importService;
        _projects = projects;
        _search = search;
        _desktop = desktopMode;
    }

    void register(URLRouter router) @safe
    {
        router.get("/", &index);
        router.post("/mindmaps", &create);
        router.post("/mindmaps/import", &importUpload);
        router.get("/mindmaps/:id", &editor);
        router.delete_("/mindmaps/:id", &remove);
        router.post("/mindmaps/:id/project", &assignProject);
        router.get("/mindmaps/:id/export.md", &exportMarkdown);
        router.get("/mindmaps/:id/export.opml", &exportOpml);
        router.get("/mindmaps/:id/export.json", &exportJson);
        router.get("/mindmaps/:id/export.mm", &exportFreeMind);
        router.get("/search", &searchPage);
        router.get("/help", &help);
        router.get("/lang/:code", &switchLanguage);
    }

private @trusted:
    void index(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto t = translatorFor(req);
        auto filter = req.query.get("project", "");
        auto maps = _queries.listMindmaps(filter);
        auto projects = _projects.listProjects();
        auto page = pageInfo(req, t("index.title"), "maps");
        bool desktop = _desktop;
        res.render!("index.dt", t, page, maps, projects, filter, desktop);
    }

    void create(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto projectId = req.form.get("projectId", "");
        try
        {
            auto dto = _commands.createMindmap(CreateMindmapRequest(req.form.get("title", ""), projectId));
            res.redirect("/mindmaps/" ~ dto.id, HTTPStatus.seeOther);
        }
        catch (DomainException e)
            res.redirect(projectId.length ? "/projects/" ~ projectId : "/", HTTPStatus.seeOther);
    }

    void assignProject(HTTPServerRequest req, HTTPServerResponse res)
    {
        try
            _commands.assignProject(req.params["id"], AssignProjectRequest(req.form.get("projectId", "")));
        catch (DomainException)
        {
        }
        res.redirect(safeLocalPath(req.form.get("back", "/")), HTTPStatus.seeOther);
    }

    void editor(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto t = translatorFor(req);
        MindmapDto map;
        try
            map = _queries.getMindmap(req.params["id"]);
        catch (NotFoundException)
        {
            res.redirect("/", HTTPStatus.seeOther);
            return;
        }
        auto page = pageInfo(req, map.title, "maps");
        string mapId = map.id;
        bool desktop = _desktop;
        res.render!("editor.dt", t, page, mapId, desktop);
    }

    /// htmx: `hx-delete` + `hx-swap="outerHTML"` removes the card with the empty answer.
    void remove(HTTPServerRequest req, HTTPServerResponse res)
    {
        try
            _commands.deleteMindmap(req.params["id"]);
        catch (NotFoundException)
        {
        }
        res.writeBody("", "text/html; charset=UTF-8");
    }

    /// Global (`/search?q=`) and project-scoped (`/search?q=&project=<id>`) search.
    void searchPage(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto t = translatorFor(req);
        SearchRequest r;
        r.query = req.query.get("q", "");
        r.projectId = req.query.get("project", "");
        SearchResultDto result;
        try
            result = _search.search(r);
        catch (NotFoundException)
        {
            r.projectId = ""; // unknown project: fall back to the global search
            result = _search.search(r);
        }
        auto projects = _projects.listProjects();
        auto page = pageInfo(req, t("search.title"), "search", result.query);
        res.render!("search.dt", t, page, result, projects);
    }

    void help(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto t = translatorFor(req);
        auto page = pageInfo(req, t("help.title"), "help");
        res.render!("help.dt", t, page);
    }

    /// `/lang/de?back=/projects` stores the language in a cookie and returns to the page.
    void switchLanguage(HTTPServerRequest req, HTTPServerResponse res)
    {
        Lang lang;
        if (parseLang(req.params["code"], lang))
        {
            auto c = res.setCookie(langCookie, lang == Lang.en ? "en" : "de", "/");
            c.maxAge = 365 * 24 * 3600;
            c.sameSite = Cookie.SameSite.lax;
        }
        res.redirect(safeLocalPath(req.query.get("back", "/")), HTTPStatus.seeOther);
    }

    void exportMarkdown(HTTPServerRequest req, HTTPServerResponse res)
    {
        download(req, res, ".md", "text/markdown; charset=UTF-8", (id) => _export.toMarkdown(id));
    }

    void exportOpml(HTTPServerRequest req, HTTPServerResponse res)
    {
        download(req, res, ".opml", "text/x-opml; charset=UTF-8", (id) => _export.toOpml(id));
    }

    void exportJson(HTTPServerRequest req, HTTPServerResponse res)
    {
        download(req, res, ".json", "application/json; charset=UTF-8", (id) => _export.toJson(id));
    }

    void exportFreeMind(HTTPServerRequest req, HTTPServerResponse res)
    {
        download(req, res, ".mm", "application/x-freemind; charset=UTF-8", (id) => _export.toFreeMind(id));
    }

    /// Multipart upload (file and/or pasted text) from the import dialog.
    /// htmx requests get `HX-Redirect` on success and an alert fragment on failure.
    void importUpload(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto t = translatorFor(req);
        bool htmx = req.headers.get("HX-Request", "") == "true";
        try
        {
            ImportRequest r;
            r.format = req.form.get("format", "auto");
            r.title = req.form.get("title", "");
            r.projectId = req.form.get("projectId", "");
            if (auto f = "file" in req.files)
            {
                auto bytes = cast(string) std.file.read(f.tempPath.toString);
                if (bytes.length)
                {
                    try
                        validate(bytes);
                    catch (UTFException)
                        throw new ValidationException("err.import.notUtf8");
                    r.content = bytes;
                    r.fileName = f.filename.name;
                }
            }
            if (r.content.length == 0)
                r.content = req.form.get("content", "");
            if (r.content.length == 0)
                throw new ValidationException("err.import.noInput");

            auto dto = _import.importAsNew(r);
            auto target = "/mindmaps/" ~ dto.id;
            if (htmx)
            {
                res.headers["HX-Redirect"] = target;
                res.writeBody("", "text/html; charset=UTF-8");
            }
            else
                res.redirect(target, HTTPStatus.seeOther);
        }
        catch (Exception e)
        {
            auto msg = cast(DomainException) e ? t.error(e) : t("err.import.failed", userMessage(t, e));
            if (htmx)
                res.writeBody(`<div class="alert alert-danger mb-0" role="alert">` ~ htmlEscape(msg) ~ `</div>`,
                    "text/html; charset=UTF-8");
            else
                res.redirect("/", HTTPStatus.seeOther);
        }
    }

    void download(HTTPServerRequest req, HTTPServerResponse res, string ext, string contentType,
        string delegate(string) produce)
    {
        auto id = req.params["id"];
        try
        {
            auto content = produce(id);
            res.headers["Content-Disposition"] = `attachment; filename="` ~ exportFileBase(_export.titleOf(id), true) ~ ext ~ `"`;
            res.writeBody(content, contentType);
        }
        catch (NotFoundException)
            res.writeBody(translatorFor(req)("err.mindmapNotFoundPlain"), HTTPStatus.notFound, "text/plain; charset=UTF-8");
    }
}
