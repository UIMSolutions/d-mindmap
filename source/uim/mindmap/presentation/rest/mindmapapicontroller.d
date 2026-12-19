/// JSON REST API (`/api/v1`) for the mindmap editor.
module uim.mindmap.presentation.rest.mindmapapicontroller;

import vibe.data.json : deserializeJson, serializeToJson;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.http.status : HTTPStatus;

import uim.mindmap.application.dtos;
import uim.mindmap.ports;
import uim.mindmap.presentation.http.errorhandling;

final class MindmapApiController
{
    private
    {
        IMindmapCommands _commands;
        IMindmapQueries _queries;
        IMindmapImportService _importer;
        IMindmapExportService _exporter;
    }

    this(IMindmapCommands commands, IMindmapQueries queries, IMindmapImportService importer,
        IMindmapExportService exporter)
    {
        _commands = commands;
        _queries = queries;
        _importer = importer;
        _exporter = exporter;
    }

    void register(URLRouter router) @safe
    {
        enum base = "/api/v1/mindmaps";
        router.get(base, &list);
        router.post(base, &create);
        router.post(base ~ "/import", &importNew);
        router.get(base ~ "/:id", &get);
        router.put(base ~ "/:id", &rename);
        router.put(base ~ "/:id/project", &assignProject);
        router.get(base ~ "/:id/backlinks", &backlinks);
        router.delete_(base ~ "/:id", &remove);
        router.post(base ~ "/:id/nodes", &addNode);
        router.patch(base ~ "/:id/nodes/:nodeId", &updateNode);
        router.delete_(base ~ "/:id/nodes/:nodeId", &deleteNode);
        router.post(base ~ "/:id/nodes/:nodeId/reparent", &reparent);
        router.post(base ~ "/:id/moves", &moveNodes);
        router.post(base ~ "/:id/layout", &layout);
        router.post(base ~ "/:id/import", &importInto);
        router.post(base ~ "/:id/exports", &saveExport);
    }

private @trusted:
    void list(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_queries.listMindmaps(req.query.get("projectId", "")));
        });
    }

    void assignProject(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_commands.assignProject(req.params["id"],
                deserializeJson!AssignProjectRequest(req.json)));
        });
    }

    void backlinks(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, { res.writeJsonBody(_queries.backlinks(req.params["id"])); });
    }

    void create(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            auto dto = _commands.createMindmap(deserializeJson!CreateMindmapRequest(req.json));
            res.writeJsonBody(dto, HTTPStatus.created);
        });
    }

    void get(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, { res.writeJsonBody(_queries.getMindmap(req.params["id"])); });
    }

    void rename(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_commands.renameMindmap(req.params["id"],
                deserializeJson!RenameMindmapRequest(req.json)));
        });
    }

    void remove(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            _commands.deleteMindmap(req.params["id"]);
            res.writeVoidBody();
            res.statusCode = HTTPStatus.noContent;
        });
    }

    void addNode(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_commands.addNode(req.params["id"],
                deserializeJson!AddNodeRequest(req.json)), HTTPStatus.created);
        });
    }

    void updateNode(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_commands.updateNode(req.params["id"], req.params["nodeId"],
                deserializeJson!UpdateNodeRequest(req.json)));
        });
    }

    void deleteNode(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_commands.deleteNode(req.params["id"], req.params["nodeId"]));
        });
    }

    void reparent(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_commands.reparentNode(req.params["id"], req.params["nodeId"],
                deserializeJson!ReparentNodeRequest(req.json)));
        });
    }

    void moveNodes(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_commands.moveNodes(req.params["id"],
                deserializeJson!MoveNodesRequest(req.json)));
        });
    }

    void layout(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_commands.applyLayout(req.params["id"],
                deserializeJson!LayoutRequest(req.json)));
        });
    }

    void importNew(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_importer.importAsNew(deserializeJson!ImportRequest(req.json)), HTTPStatus.created);
        });
    }

    void importInto(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_importer.importInto(req.params["id"], deserializeJson!ImportIntoRequest(req.json)));
        });
    }

    /// Stores an export in the export directory (used by the WebView desktop shell).
    void saveExport(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            auto r = deserializeJson!SaveExportRequest(req.json);
            res.writeJsonBody(_exporter.saveExport(req.params["id"], r.format, decodePayload(r.data)),
                HTTPStatus.created);
        });
    }
}

/// Accepts plain base64 or a `data:<mime>;base64,` URL.
private const(ubyte)[] decodePayload(string data)
{
    import std.base64 : Base64, Base64Exception;
    import std.string : indexOf;
    import uim.mindmap.domain.exceptions : ValidationException;

    if (data.length == 0)
        return null;
    auto comma = data.indexOf(',');
    if (data.length > 5 && data[0 .. 5] == "data:" && comma > 0)
        data = data[comma + 1 .. $];
    try
        return Base64.decode(data);
    catch (Base64Exception)
        throw new ValidationException("err.export.base64");
}
