module uim.mindmap.application.usecases.mindmapqueryinteractor;

import std.algorithm : map, sort;
import std.array : array;

import uim.mindmap.application.dtos;
import uim.mindmap.application.usecases.common;
import uim.mindmap.domain;
import uim.mindmap.ports;

final class MindmapQueryInteractor : IMindmapQueries
{
    private IMindmapRepository _repository;

    this(IMindmapRepository repository)
    {
        _repository = repository;
    }

    MindmapSummaryDto[] listMindmaps()
    {
        auto maps = _repository.findAll();
        maps.sort!((a, b) => a.updatedAt > b.updatedAt);
        return maps.map!(m => toSummaryDto(m)).array;
    }

    MindmapDto getMindmap(string mindmapId)
    {
        return toDto(loadOrThrow(_repository, mindmapId));
    }
}
