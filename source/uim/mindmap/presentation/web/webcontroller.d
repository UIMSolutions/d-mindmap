/// Server-side rendered pages (Diet templates + tabler.io + htmx).
module uim.mindmap.presentation.web.webcontroller;

import std.algorithm : map;
import std.array : array;
import std.ascii : isAlphaNum;
import std.string : replace;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import vibe.http.status : HTTPStatus;

static import std.file;
import std.utf : UTFException, validate;
import vibe.textfilter.html : htmlEscape;

import uim.mindmap.application.dtos;
import uim.mindmap.application.services.mindmapexportservice : exportFileBase;
import uim.mindmap.domain.exceptions;
import uim.mindmap.ports;

final class WebController
{
    private
    {
        IMindmapCommands _commands;
        IMindmapQueries _queries;
        IMindmapExportService _export;
        IMindmapImportService _import;
        bool _desktop;
    }

    this(IMindmapCommands commands, IMindmapQueries queries, IMindmapExportService exportService,
        IMindmapImportService importService, bool desktopMode)
    {
        _commands = commands;
        _queries = queries;
        _export = exportService;
        _import = importService;
        _desktop = desktopMode;
    }

    void register(URLRouter router) @safe
    {
        router.get("/", &index);
        router.post("/mindmaps", &create);
        router.post("/mindmaps/import", &importUpload);
        router.get("/mindmaps/:id", &editor);
        router.delete_("/mindmaps/:id", &remove);
        router.get("/mindmaps/:id/export.md", &exportMarkdown);
        router.get("/mindmaps/:id/export.opml", &exportOpml);
        router.get("/mindmaps/:id/export.json", &exportJson);
        router.get("/mindmaps/:id/export.mm", &exportFreeMind);
    }

private @trusted:
    void index(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto maps = _queries.listMindmaps();
        string pageTitle = "Mindmaps";
        bool desktop = _desktop;
        res.render!("index.dt", pageTitle, maps, desktop);
    }

    void create(HTTPServerRequest req, HTTPServerResponse res)
    {
        try
        {
            auto dto = _commands.createMindmap(CreateMindmapRequest(req.form.get("title", "")));
            res.redirect("/mindmaps/" ~ dto.id, HTTPStatus.seeOther);
        }
        catch (ValidationException e)
            res.redirect("/", HTTPStatus.seeOther);
    }

    void editor(HTTPServerRequest req, HTTPServerResponse res)
    {
        MindmapDto map;
        try
            map = _queries.getMindmap(req.params["id"]);
        catch (NotFoundException)
        {
            res.redirect("/", HTTPStatus.seeOther);
            return;
        }
        string pageTitle = map.title;
        string mapId = map.id;
        bool desktop = _desktop;
        res.render!("editor.dt", pageTitle, mapId, desktop);
    }

    /// htmx: `hx-delete` + `hx-swap="outerHTML"` removes the card with the empty answer.
    void remove(HTTPServerRequest req, HTTPServerResponse res)
    {
        try
            _commands.deleteMindmap(req.params["id"]);
        catch (NotFoundException)
        {
        }
        res.writeBody("", "text/html; charset=UTF-8");
    }

    void exportMarkdown(HTTPServerRequest req, HTTPServerResponse res)
    {
        download(req, res, ".md", "text/markdown; charset=UTF-8", (id) => _export.toMarkdown(id));
    }

    void exportOpml(HTTPServerRequest req, HTTPServerResponse res)
    {
        download(req, res, ".opml", "text/x-opml; charset=UTF-8", (id) => _export.toOpml(id));
    }

    void exportJson(HTTPServerRequest req, HTTPServerResponse res)
    {
        download(req, res, ".json", "application/json; charset=UTF-8", (id) => _export.toJson(id));
    }

    void exportFreeMind(HTTPServerRequest req, HTTPServerResponse res)
    {
        download(req, res, ".mm", "application/x-freemind; charset=UTF-8", (id) => _export.toFreeMind(id));
    }

    /// Multipart upload (file and/or pasted text) from the import dialog.
    /// htmx requests get `HX-Redirect` on success and an alert fragment on failure.
    void importUpload(HTTPServerRequest req, HTTPServerResponse res)
    {
        bool htmx = req.headers.get("HX-Request", "") == "true";
        try
        {
            ImportRequest r;
            r.format = req.form.get("format", "auto");
            r.title = req.form.get("title", "");
            if (auto f = "file" in req.files)
            {
                auto bytes = cast(string) std.file.read(f.tempPath.toString);
                if (bytes.length)
                {
                    try
                        validate(bytes);
                    catch (UTFException)
                        throw new ValidationException("Die Datei ist keine UTF-8-Textdatei");
                    r.content = bytes;
                    r.fileName = f.filename.name;
                }
            }
            if (r.content.length == 0)
                r.content = req.form.get("content", "");
            if (r.content.length == 0)
                throw new ValidationException("Bitte eine Datei wählen oder Text einfügen");

            auto dto = _import.importAsNew(r);
            auto target = "/mindmaps/" ~ dto.id;
            if (htmx)
            {
                res.headers["HX-Redirect"] = target;
                res.writeBody("", "text/html; charset=UTF-8");
            }
            else
                res.redirect(target, HTTPStatus.seeOther);
        }
        catch (Exception e)
        {
            auto msg = cast(DomainException) e ? e.msg : "Import fehlgeschlagen: " ~ e.msg;
            if (htmx)
                res.writeBody(`<div class="alert alert-danger mb-0" role="alert">` ~ htmlEscape(msg) ~ `</div>`,
                    "text/html; charset=UTF-8");
            else
                res.redirect("/", HTTPStatus.seeOther);
        }
    }

    void download(HTTPServerRequest req, HTTPServerResponse res, string ext, string contentType,
        string delegate(string) produce)
    {
        auto id = req.params["id"];
        try
        {
            auto content = produce(id);
            res.headers["Content-Disposition"] = `attachment; filename="` ~ exportFileBase(_export.titleOf(id), true) ~ ext ~ `"`;
            res.writeBody(content, contentType);
        }
        catch (NotFoundException)
            res.writeBody("Mindmap nicht gefunden", HTTPStatus.notFound, "text/plain; charset=UTF-8");
    }
}

