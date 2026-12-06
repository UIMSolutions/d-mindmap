module uim.mindmap.application.dtos.mindmapdtos;

struct NodeDto
{
    string id;
    string parentId; // empty for the root
    string text;
    double x;
    double y;
    string color;
    string shape;
    bool collapsed;
}

struct MindmapDto
{
    string id;
    string title;
    string createdAt;
    string updatedAt;
    NodeDto[] nodes;
}

struct MindmapSummaryDto
{
    string id;
    string title;
    size_t nodeCount;
    string createdAt;
    string updatedAt;
}

struct ExportSavedDto
{
    string path;
    string fileName;
    size_t bytes;
}
