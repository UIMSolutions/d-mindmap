/// Server-side rendered pages to create and manage projects and persons.
module uim.mindmap.presentation.web.organisationwebcontroller;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import vibe.http.status : HTTPStatus;

import uim.mindmap.application.dtos;
import uim.mindmap.domain.exceptions;
import uim.mindmap.ports;
import uim.mindmap.presentation.i18n;
import uim.mindmap.presentation.web.pageinfo;

final class OrganisationWebController
{
    private
    {
        IProjectUseCases _projects;
        IPersonUseCases _persons;
        IMindmapQueries _maps;
        ISearchQueries _search;
    }

    this(IProjectUseCases projects, IPersonUseCases persons, IMindmapQueries maps, ISearchQueries search)
    {
        _projects = projects;
        _persons = persons;
        _maps = maps;
        _search = search;
    }

    void register(URLRouter router) @safe
    {
        router.get("/projects", &projectList);
        router.post("/projects", &projectCreate);
        router.get("/projects/:id", &projectDetail);
        router.post("/projects/:id", &projectUpdate);
        router.post("/projects/:id/delete", &projectDeleteForm);
        router.delete_("/projects/:id", &projectDeleteHtmx);

        router.get("/persons", &personList);
        router.post("/persons", &personCreate);
        router.get("/persons/:id", &personDetail);
        router.post("/persons/:id", &personUpdate);
        router.post("/persons/:id/delete", &personDeleteForm);
        router.delete_("/persons/:id", &personDeleteHtmx);
    }

private @trusted:
    // ---- projects -------------------------------------------------------------

    void projectList(HTTPServerRequest req, HTTPServerResponse res)
    {
        renderProjects(req, res, "");
    }

    void renderProjects(HTTPServerRequest req, HTTPServerResponse res, string error)
    {
        auto t = translatorFor(req);
        auto projects = _projects.listProjects();
        auto page = pageInfo(req, t("projects.title"), "projects");
        res.render!("projects.dt", t, page, projects, error);
    }

    void projectCreate(HTTPServerRequest req, HTTPServerResponse res)
    {
        try
        {
            auto p = _projects.createProject(SaveProjectRequest(req.form.get("name", ""),
                req.form.get("description", "")));
            res.redirect("/projects/" ~ p.id, HTTPStatus.seeOther);
        }
        catch (DomainException e)
        {
            res.statusCode = HTTPStatus.badRequest;
            renderProjects(req, res, translatorFor(req).error(e));
        }
    }

    void projectDetail(HTTPServerRequest req, HTTPServerResponse res)
    {
        renderProject(req, res, "");
    }

    /// Project page with its maps and the project-specific search (`?q=`).
    void renderProject(HTTPServerRequest req, HTTPServerResponse res, string error)
    {
        auto t = translatorFor(req);
        ProjectDto project;
        try
            project = _projects.getProject(req.params["id"]);
        catch (NotFoundException)
        {
            res.redirect("/projects", HTTPStatus.seeOther);
            return;
        }
        auto maps = _maps.listMindmaps(project.id);
        SearchRequest sr;
        sr.query = req.query.get("q", "");
        sr.projectId = project.id;
        auto result = _search.search(sr);
        auto page = pageInfo(req, project.name, "projects");
        res.render!("project.dt", t, page, project, maps, result, error);
    }

    void projectUpdate(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto id = req.params["id"];
        try
        {
            _projects.updateProject(id, SaveProjectRequest(req.form.get("name", ""), req.form.get("description", "")));
            res.redirect("/projects/" ~ id, HTTPStatus.seeOther);
        }
        catch (NotFoundException)
            res.redirect("/projects", HTTPStatus.seeOther);
        catch (DomainException e)
        {
            res.statusCode = HTTPStatus.badRequest;
            renderProject(req, res, translatorFor(req).error(e));
        }
    }

    void projectDeleteForm(HTTPServerRequest req, HTTPServerResponse res)
    {
        try
            _projects.deleteProject(req.params["id"]);
        catch (NotFoundException)
        {
        }
        res.redirect("/projects", HTTPStatus.seeOther);
    }

    void projectDeleteHtmx(HTTPServerRequest req, HTTPServerResponse res)
    {
        try
            _projects.deleteProject(req.params["id"]);
        catch (NotFoundException)
        {
        }
        res.writeBody("", "text/html; charset=UTF-8");
    }

    // ---- persons --------------------------------------------------------------

    void personList(HTTPServerRequest req, HTTPServerResponse res)
    {
        renderPersons(req, res, "", PersonDto.init);
    }

    void renderPersons(HTTPServerRequest req, HTTPServerResponse res, string error, PersonDto person)
    {
        auto t = translatorFor(req);
        auto persons = _persons.listPersons();
        auto page = pageInfo(req, t("persons.title"), "persons");
        res.render!("persons.dt", t, page, persons, error, person);
    }

    SavePersonRequest personForm(HTTPServerRequest req)
    {
        return SavePersonRequest(req.form.get("name", ""), req.form.get("email", ""), req.form.get("role", ""));
    }

    void personCreate(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto form = personForm(req);
        try
        {
            _persons.createPerson(form);
            res.redirect("/persons", HTTPStatus.seeOther);
        }
        catch (DomainException e)
        {
            res.statusCode = HTTPStatus.badRequest;
            PersonDto entered;
            entered.name = form.name;
            entered.email = form.email;
            entered.role = form.role;
            renderPersons(req, res, translatorFor(req).error(e), entered);
        }
    }

    void personDetail(HTTPServerRequest req, HTTPServerResponse res)
    {
        renderPerson(req, res, "", null);
    }

    void renderPerson(HTTPServerRequest req, HTTPServerResponse res, string error, SavePersonRequest* entered)
    {
        auto t = translatorFor(req);
        PersonDto person;
        AssignmentDto[] assignments;
        try
        {
            person = _persons.getPerson(req.params["id"]);
            assignments = _persons.assignmentsOf(person.id);
        }
        catch (NotFoundException)
        {
            res.redirect("/persons", HTTPStatus.seeOther);
            return;
        }
        auto page = pageInfo(req, person.name, "persons");
        if (entered !is null)
        {
            person.name = entered.name;
            person.email = entered.email;
            person.role = entered.role;
        }
        res.render!("person.dt", t, page, person, assignments, error);
    }

    void personUpdate(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto id = req.params["id"];
        auto form = personForm(req);
        try
        {
            _persons.updatePerson(id, form);
            res.redirect("/persons/" ~ id, HTTPStatus.seeOther);
        }
        catch (NotFoundException)
            res.redirect("/persons", HTTPStatus.seeOther);
        catch (DomainException e)
        {
            res.statusCode = HTTPStatus.badRequest;
            renderPerson(req, res, translatorFor(req).error(e), &form);
        }
    }

    void personDeleteForm(HTTPServerRequest req, HTTPServerResponse res)
    {
        try
            _persons.deletePerson(req.params["id"]);
        catch (NotFoundException)
        {
        }
        res.redirect("/persons", HTTPStatus.seeOther);
    }

    void personDeleteHtmx(HTTPServerRequest req, HTTPServerResponse res)
    {
        try
            _persons.deletePerson(req.params["id"]);
        catch (NotFoundException)
        {
        }
        res.writeBody("", "text/html; charset=UTF-8");
    }
}
