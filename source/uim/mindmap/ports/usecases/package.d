/// Driving ports: what the application offers to its adapters.
module uim.mindmap.ports.usecases;

import uim.mindmap.application.dtos;

/// Read side.
interface IMindmapQueries
{
    MindmapSummaryDto[] listMindmaps();
    MindmapDto getMindmap(string mindmapId);
}

/// Write side. Every command returns the new state of the whole map.
interface IMindmapCommands
{
    MindmapDto createMindmap(CreateMindmapRequest request);
    MindmapDto renameMindmap(string mindmapId, RenameMindmapRequest request);
    void deleteMindmap(string mindmapId);

    MindmapDto addNode(string mindmapId, AddNodeRequest request);
    MindmapDto updateNode(string mindmapId, string nodeId, UpdateNodeRequest request);
    MindmapDto moveNodes(string mindmapId, MoveNodesRequest request);
    MindmapDto reparentNode(string mindmapId, string nodeId, ReparentNodeRequest request);
    MindmapDto deleteNode(string mindmapId, string nodeId);
    MindmapDto applyLayout(string mindmapId, LayoutRequest request);
}
