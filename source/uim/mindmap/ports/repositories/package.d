/// Driven ports: persistence of the aggregates.
module uim.mindmap.ports.repositories;

import uim.mindmap.domain;

interface IMindmapRepository
{
    /// Returns null if the mindmap does not exist.
    Mindmap findById(MindmapId id);
    Mindmap[] findAll();
    void save(Mindmap mindmap);
    /// Returns false if nothing was removed.
    bool remove(MindmapId id);
}

interface IProjectRepository
{
    /// Returns null if the project does not exist.
    Project findById(ProjectId id);
    Project[] findAll();
    void save(Project project);
    bool remove(ProjectId id);
}

interface IPersonRepository
{
    /// Returns null if the person does not exist.
    Person findById(PersonId id);
    Person[] findAll();
    void save(Person person);
    bool remove(PersonId id);
}
