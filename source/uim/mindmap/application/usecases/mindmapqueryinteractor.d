module uim.mindmap.application.usecases.mindmapqueryinteractor;

import std.algorithm : filter, map, sort;
import std.array : array;

import uim.mindmap.application.dtos;
import uim.mindmap.application.usecases.common;
import uim.mindmap.domain;
import uim.mindmap.ports;

final class MindmapQueryInteractor : IMindmapQueries
{
    private IMindmapRepository _repository;
    private IProjectRepository _projects;

    this(IMindmapRepository repository, IProjectRepository projects = null)
    {
        _repository = repository;
        _projects = projects;
    }

    MindmapSummaryDto[] listMindmaps(string projectFilter = "")
    {
        string[string] names;
        if (_projects !is null)
            foreach (p; _projects.findAll())
                names[p.id.value] = p.name;

        auto maps = _repository.findAll()
            .filter!(m => projectFilter.length == 0
                    || (projectFilter == "-" ? m.projectId.isEmpty : m.projectId.value == projectFilter))
            .array;
        maps.sort!((a, b) => a.updatedAt > b.updatedAt);
        return maps.map!(m => toSummaryDto(m, names.get(m.projectId.value, null))).array;
    }

    MindmapDto getMindmap(string mindmapId)
    {
        return toDto(loadOrThrow(_repository, mindmapId));
    }

    BacklinkDto[] backlinks(string mindmapId)
    {
        auto target = loadOrThrow(_repository, mindmapId).id;
        BacklinkDto[] result;
        foreach (m; _repository.findAll())
            if (m.id != target)
                foreach (n; m.nodesLinkingTo(target))
                    result ~= BacklinkDto(m.id.value, m.title, n.id.value, n.text);
        result.sort!((a, b) => a.mindmapTitle < b.mindmapTitle);
        return result;
    }
}
