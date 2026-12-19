/// Request models. Optional fields use `Nullable` so partial updates are possible.
module uim.mindmap.application.dtos.requests;

import std.typecons : Nullable;
import vibe.data.serialization : optional;

struct CreateMindmapRequest
{
    string title;
    @optional string projectId;
}

struct RenameMindmapRequest
{
    string title;
}

struct AddNodeRequest
{
    string parentId;
    string text;
    double x = 0;
    double y = 0;
}

struct UpdateNodeRequest
{
    @optional Nullable!string text;
    @optional Nullable!string color;
    @optional bool colorWholeBranch;
    @optional Nullable!string shape;
    @optional Nullable!bool collapsed;
    @optional Nullable!double x;
    @optional Nullable!double y;
    /// Multi-line description of the element ("" clears it).
    @optional Nullable!string description;
    /// Replaces the assigned persons.
    @optional Nullable!(string[]) assigneeIds;
    /// Id of the mindmap to link to ("" removes the link).
    @optional Nullable!string linkedMindmapId;
}

struct NodeMoveDto
{
    string nodeId;
    double x;
    double y;
}

struct MoveNodesRequest
{
    NodeMoveDto[] moves;
}

struct ReparentNodeRequest
{
    string parentId;
}

struct LayoutRequest
{
    string kind = "radial";
}

/// Import of a document (Markdown, OPML, FreeMind, JSON).
struct ImportRequest
{
    /// "auto" | "markdown" | "opml" | "freemind" | "json"
    @optional string format = "auto";
    /// Used for format detection by extension.
    @optional string fileName;
    string content;
    /// Overrides the title taken from the document (new maps only).
    @optional string title;
    /// Project of the new map (optional).
    @optional string projectId;
}

/// Import into an existing map below `parentId`.
struct ImportIntoRequest
{
    string parentId;
    @optional string format = "auto";
    @optional string fileName;
    string content;
}

/// Saves an export on the server (desktop / WebView mode, where downloads are unavailable).
struct SaveExportRequest
{
    /// "md" | "opml" | "json" | "mm" (rendered by the server) or "png" | "svg" (rendered by the client)
    string format;
    /// Client-rendered content as base64 or data URL (png, svg only).
    @optional string data;
}

/// Assigns a map to a project; empty `projectId` removes the assignment.
struct AssignProjectRequest
{
    @optional string projectId;
}

struct SaveProjectRequest
{
    string name;
    @optional string description;
}

struct SavePersonRequest
{
    string name;
    @optional string email;
    @optional string role;
}

struct SearchRequest
{
    string query;
    /// Restricts the search to one project (empty = everything).
    @optional string projectId;
    @optional size_t limit = 200;
}
