/// Driving ports for application services.
module uim.mindmap.ports.services;

import uim.mindmap.application.dtos;

/// Exports a mindmap into interchange formats.
interface IMindmapExportService
{
    /// Nested Markdown bullet list.
    string toMarkdown(string mindmapId);
    /// OPML 2.0 outline (importable in most outliners / mindmap tools).
    string toOpml(string mindmapId);
    /// Lossless native JSON (positions, colours, shapes) – re-importable.
    string toJson(string mindmapId);
    /// FreeMind / Freeplane `.mm` XML.
    string toFreeMind(string mindmapId);
    /// Title of the map, e.g. for download file names.
    string titleOf(string mindmapId);
    /// Writes an export into the export directory and returns where it went.
    /// `rendered` is required for client-rendered formats (png, svg).
    ExportSavedDto saveExport(string mindmapId, string format, const(ubyte)[] rendered);
}

/// Imports documents into mindmaps.
interface IMindmapImportService
{
    /// Creates a new mindmap from a document.
    MindmapDto importAsNew(ImportRequest request);
    /// Grafts the document's tree below `parentId` of an existing map.
    MindmapDto importInto(string mindmapId, ImportIntoRequest request);
}
