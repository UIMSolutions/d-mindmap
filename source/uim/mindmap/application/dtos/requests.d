/// Request models. Optional fields use `Nullable` so partial updates are possible.
module uim.mindmap.application.dtos.requests;

import std.typecons : Nullable;
import vibe.data.serialization : optional;

struct CreateMindmapRequest
{
    string title;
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
