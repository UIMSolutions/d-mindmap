/// Aggregate root: a project groups mindmaps.
module uim.mindmap.domain.entities.project;

import std.datetime.systime : SysTime;

import uim.mindmap.domain.entities.textrules;
import uim.mindmap.domain.types;

final class Project
{
    private
    {
        ProjectId _id;
        string _name;
        string _description;
        SysTime _createdAt;
        SysTime _updatedAt;
    }

    this(ProjectId id, string name, string description, SysTime now) @safe
    {
        _id = id;
        _name = validateName(name);
        _description = validateDescription(description);
        _createdAt = now;
        _updatedAt = now;
    }

    /// Rebuilds a project from persisted state.
    static Project restore(ProjectId id, string name, string description, SysTime createdAt, SysTime updatedAt) @safe
    {
        auto p = new Project(id, name, description, createdAt);
        p._updatedAt = updatedAt;
        return p;
    }

    @safe pure nothrow
    {
        ProjectId id() const @nogc { return _id; }
        string name() const @nogc { return _name; }
        string description() const @nogc { return _description; }
        SysTime createdAt() const { return _createdAt; }
        SysTime updatedAt() const { return _updatedAt; }
    }

    void update(string name, string description, SysTime now) @safe
    {
        _name = validateName(name);
        _description = validateDescription(description);
        _updatedAt = now;
    }

private:
    static string validateName(string name) @safe
    {
        return requireText(name, maxNameLength, "err.projectNameEmpty", "err.projectNameTooLong");
    }

    static string validateDescription(string d) @safe
    {
        return optionalText(d, maxDescriptionLength, "err.descriptionTooLong");
    }
}

unittest
{
    import std.datetime.systime : Clock;
    import uim.mindmap.domain.exceptions;

    auto p = new Project(ProjectId.generate(), " Website ", "Relaunch", Clock.currTime);
    assert(p.name == "Website" && p.description == "Relaunch");
    bool thrown;
    try p.update("", "", Clock.currTime);
    catch (ValidationException e) thrown = e.key == "err.projectNameEmpty";
    assert(thrown && p.name == "Website");
}
