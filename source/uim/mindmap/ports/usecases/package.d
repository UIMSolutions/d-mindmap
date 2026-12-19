/// Driving ports: what the application offers to its adapters.
module uim.mindmap.ports.usecases;

import uim.mindmap.application.dtos;

/// Read side of mindmaps.
interface IMindmapQueries
{
    /// `projectFilter`: "" = all maps, "-" = maps without project, otherwise a project id.
    MindmapSummaryDto[] listMindmaps(string projectFilter = "");
    MindmapDto getMindmap(string mindmapId);
    /// Elements of other maps that link to this map.
    BacklinkDto[] backlinks(string mindmapId);
}

/// Write side of mindmaps. Every command returns the new state of the whole map.
interface IMindmapCommands
{
    MindmapDto createMindmap(CreateMindmapRequest request);
    MindmapDto renameMindmap(string mindmapId, RenameMindmapRequest request);
    MindmapDto assignProject(string mindmapId, AssignProjectRequest request);
    void deleteMindmap(string mindmapId);

    MindmapDto addNode(string mindmapId, AddNodeRequest request);
    MindmapDto updateNode(string mindmapId, string nodeId, UpdateNodeRequest request);
    MindmapDto moveNodes(string mindmapId, MoveNodesRequest request);
    MindmapDto reparentNode(string mindmapId, string nodeId, ReparentNodeRequest request);
    MindmapDto deleteNode(string mindmapId, string nodeId);
    MindmapDto applyLayout(string mindmapId, LayoutRequest request);
}

/// Projects: create, manage, list.
interface IProjectUseCases
{
    ProjectDto[] listProjects();
    ProjectDto getProject(string projectId);
    ProjectDto createProject(SaveProjectRequest request);
    ProjectDto updateProject(string projectId, SaveProjectRequest request);
    /// Deletes the project; its mindmaps are kept and become unassigned.
    void deleteProject(string projectId);
}

/// Persons that can be assigned to mindmap elements.
interface IPersonUseCases
{
    PersonDto[] listPersons();
    PersonDto getPerson(string personId);
    PersonDto createPerson(SavePersonRequest request);
    PersonDto updatePerson(string personId, SavePersonRequest request);
    /// Deletes the person and removes all of its assignments.
    void deletePerson(string personId);
    /// All elements the person is assigned to.
    AssignmentDto[] assignmentsOf(string personId);
}

/// Full-text search across all mindmaps or within one project.
interface ISearchQueries
{
    SearchResultDto search(SearchRequest request);
}
