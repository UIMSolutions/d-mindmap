module uim.mindmap.application.usecases.common;

import uim.mindmap.domain;
import uim.mindmap.ports.repositories;

Mindmap loadOrThrow(IMindmapRepository repository, string mindmapId)
{
    auto m = repository.findById(MindmapId(mindmapId));
    if (m is null)
        throw new NotFoundException("Mindmap '" ~ mindmapId ~ "' nicht gefunden");
    return m;
}
