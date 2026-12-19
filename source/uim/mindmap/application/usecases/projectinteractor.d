/// Use cases for projects.
module uim.mindmap.application.usecases.projectinteractor;

import std.algorithm : count, map, sort;
import std.array : array;
import std.datetime.systime : Clock, SysTime;
import std.uni : icmp;

import uim.mindmap.application.dtos;
import uim.mindmap.application.usecases.common;
import uim.mindmap.domain;
import uim.mindmap.ports;

final class ProjectInteractor : IProjectUseCases
{
    private
    {
        IProjectRepository _projects;
        IMindmapRepository _maps;
        IMindmapEventPublisher _events;
        SysTime delegate() _clock;
    }

    this(IProjectRepository projects, IMindmapRepository maps, IMindmapEventPublisher events = null,
        SysTime delegate() clock = null)
    {
        _projects = projects;
        _maps = maps;
        _events = events;
        _clock = clock !is null ? clock : () => Clock.currTime;
    }

    ProjectDto[] listProjects()
    {
        auto maps = _maps.findAll();
        auto list = _projects.findAll();
        list.sort!((a, b) => icmp(a.name, b.name) < 0);
        return list.map!(p => toDto(p, maps.count!(m => m.projectId == p.id))).array;
    }

    ProjectDto getProject(string projectId)
    {
        auto p = loadProjectOrThrow(_projects, projectId);
        return toDto(p, _maps.findAll().count!(m => m.projectId == p.id));
    }

    ProjectDto createProject(SaveProjectRequest request)
    {
        auto p = new Project(ProjectId.generate(), request.name, request.description, _clock());
        _projects.save(p);
        return toDto(p, 0);
    }

    ProjectDto updateProject(string projectId, SaveProjectRequest request)
    {
        auto p = loadProjectOrThrow(_projects, projectId);
        p.update(request.name, request.description, _clock());
        _projects.save(p);
        return getProject(projectId);
    }

    void deleteProject(string projectId)
    {
        auto p = loadProjectOrThrow(_projects, projectId);
        auto now = _clock();
        foreach (m; _maps.findAll())
            if (m.projectId == p.id)
            {
                m.assignToProject(ProjectId.init, now);
                _maps.save(m);
                if (_events !is null)
                    _events.publish(m.id.value, "changed", m.updatedAt.toISOExtString);
            }
        _projects.remove(p.id);
    }
}

unittest
{
    import uim.mindmap.persistence.repositories;

    auto maps = new MemoryMindmapRepository;
    auto projects = new MemoryProjectRepository;
    auto uc = new ProjectInteractor(projects, maps);

    auto p = uc.createProject(SaveProjectRequest("Website", "Relaunch"));
    auto m = new Mindmap(MindmapId.generate(), "Sitemap", Clock.currTime, ProjectId(p.id));
    maps.save(m);
    assert(uc.getProject(p.id).mindmapCount == 1);
    assert(uc.updateProject(p.id, SaveProjectRequest("Web", "")).name == "Web");

    uc.deleteProject(p.id);
    assert(uc.listProjects().length == 0);
    assert(maps.findById(m.id) !is null && maps.findById(m.id).projectId.isEmpty, "maps survive, unassigned");
}
