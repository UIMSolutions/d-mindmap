module uim.mindmap.application.usecases.common;

import uim.mindmap.domain;
import uim.mindmap.ports.repositories;

Mindmap loadOrThrow(IMindmapRepository repository, string mindmapId)
{
    auto m = repository.findById(MindmapId(mindmapId));
    if (m is null)
        throw new NotFoundException("err.mindmapNotFound", [mindmapId]);
    return m;
}

Project loadProjectOrThrow(IProjectRepository repository, string projectId)
{
    auto p = repository is null ? null : repository.findById(ProjectId(projectId));
    if (p is null)
        throw new NotFoundException("err.projectNotFound", [projectId]);
    return p;
}

Person loadPersonOrThrow(IPersonRepository repository, string personId)
{
    auto p = repository is null ? null : repository.findById(PersonId(personId));
    if (p is null)
        throw new NotFoundException("err.personNotFound", [personId]);
    return p;
}

/// Validates an optional project reference ("" = none).
ProjectId projectRef(IProjectRepository repository, string projectId)
{
    if (projectId.length == 0)
        return ProjectId.init;
    return loadProjectOrThrow(repository, projectId).id;
}
