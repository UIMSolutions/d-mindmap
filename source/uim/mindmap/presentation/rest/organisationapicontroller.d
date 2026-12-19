/// JSON REST API (`/api/v1`) for projects, persons and the search.
module uim.mindmap.presentation.rest.organisationapicontroller;

import std.conv : to, ConvException;
import vibe.data.json : deserializeJson;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.http.status : HTTPStatus;

import uim.mindmap.application.dtos;
import uim.mindmap.ports;
import uim.mindmap.presentation.http.errorhandling;

final class OrganisationApiController
{
    private
    {
        IProjectUseCases _projects;
        IPersonUseCases _persons;
        ISearchQueries _search;
    }

    this(IProjectUseCases projects, IPersonUseCases persons, ISearchQueries search)
    {
        _projects = projects;
        _persons = persons;
        _search = search;
    }

    void register(URLRouter router) @safe
    {
        router.get("/api/v1/projects", &listProjects);
        router.post("/api/v1/projects", &createProject);
        router.get("/api/v1/projects/:id", &getProject);
        router.put("/api/v1/projects/:id", &updateProject);
        router.delete_("/api/v1/projects/:id", &deleteProject);

        router.get("/api/v1/persons", &listPersons);
        router.post("/api/v1/persons", &createPerson);
        router.get("/api/v1/persons/:id", &getPerson);
        router.put("/api/v1/persons/:id", &updatePerson);
        router.delete_("/api/v1/persons/:id", &deletePerson);
        router.get("/api/v1/persons/:id/assignments", &assignments);

        router.get("/api/v1/search", &search);
    }

private @trusted:
    void listProjects(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, { res.writeJsonBody(_projects.listProjects()); });
    }

    void createProject(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_projects.createProject(deserializeJson!SaveProjectRequest(req.json)), HTTPStatus.created);
        });
    }

    void getProject(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, { res.writeJsonBody(_projects.getProject(req.params["id"])); });
    }

    void updateProject(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_projects.updateProject(req.params["id"], deserializeJson!SaveProjectRequest(req.json)));
        });
    }

    void deleteProject(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            _projects.deleteProject(req.params["id"]);
            res.statusCode = HTTPStatus.noContent;
            res.writeVoidBody();
        });
    }

    void listPersons(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, { res.writeJsonBody(_persons.listPersons()); });
    }

    void createPerson(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_persons.createPerson(deserializeJson!SavePersonRequest(req.json)), HTTPStatus.created);
        });
    }

    void getPerson(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, { res.writeJsonBody(_persons.getPerson(req.params["id"])); });
    }

    void updatePerson(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            res.writeJsonBody(_persons.updatePerson(req.params["id"], deserializeJson!SavePersonRequest(req.json)));
        });
    }

    void deletePerson(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            _persons.deletePerson(req.params["id"]);
            res.statusCode = HTTPStatus.noContent;
            res.writeVoidBody();
        });
    }

    void assignments(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, { res.writeJsonBody(_persons.assignmentsOf(req.params["id"])); });
    }

    /// `GET /api/v1/search?q=…[&projectId=…][&limit=…]`
    void search(HTTPServerRequest req, HTTPServerResponse res)
    {
        withJsonErrors(req, res, {
            SearchRequest r;
            r.query = req.query.get("q", "");
            r.projectId = req.query.get("projectId", "");
            try
                r.limit = req.query.get("limit", "200").to!size_t;
            catch (ConvException)
                r.limit = 200;
            res.writeJsonBody(_search.search(r));
        });
    }
}
