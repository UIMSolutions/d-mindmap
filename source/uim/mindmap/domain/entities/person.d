/// Aggregate root: a person that can be assigned to mindmap elements.
module uim.mindmap.domain.entities.person;

import std.algorithm : canFind, count;
import std.datetime.systime : SysTime;
import std.string : strip;

import uim.mindmap.domain.entities.textrules;
import uim.mindmap.domain.exceptions;
import uim.mindmap.domain.types;

final class Person
{
    private
    {
        PersonId _id;
        string _name;
        string _email; // optional
        string _role;  // optional, e.g. "Product Owner"
        SysTime _createdAt;
        SysTime _updatedAt;
    }

    this(PersonId id, string name, string email, string role, SysTime now) @safe
    {
        _id = id;
        set(name, email, role);
        _createdAt = now;
        _updatedAt = now;
    }

    /// Rebuilds a person from persisted state.
    static Person restore(PersonId id, string name, string email, string role,
        SysTime createdAt, SysTime updatedAt) @safe
    {
        auto p = new Person(id, name, email, role, createdAt);
        p._updatedAt = updatedAt;
        return p;
    }

    @safe pure nothrow
    {
        PersonId id() const @nogc { return _id; }
        string name() const @nogc { return _name; }
        string email() const @nogc { return _email; }
        string role() const @nogc { return _role; }
        SysTime createdAt() const { return _createdAt; }
        SysTime updatedAt() const { return _updatedAt; }
    }

    void update(string name, string email, string role, SysTime now) @safe
    {
        set(name, email, role);
        _updatedAt = now;
    }

private:
    void set(string name, string email, string role) @safe
    {
        auto n = requireText(name, maxNameLength, "err.personNameEmpty", "err.personNameTooLong");
        auto e = email.strip;
        if (e.length && (e.length > 254 || e.count('@') != 1 || e[0] == '@' || e[$ - 1] == '@' || e.canFind(' ')))
            throw new ValidationException("err.invalidEmail", [e]);
        auto r = optionalText(role, maxNameLength, "err.roleTooLong");
        _name = n;
        _email = e;
        _role = r;
    }
}

unittest
{
    import std.datetime.systime : Clock;

    auto p = new Person(PersonId.generate(), " Ada ", " ada@example.org ", "Dev", Clock.currTime);
    assert(p.name == "Ada" && p.email == "ada@example.org");
    bool thrown;
    try p.update("Ada", "kein-mail", "", Clock.currTime);
    catch (ValidationException e) thrown = e.key == "err.invalidEmail";
    assert(thrown && p.email == "ada@example.org");
}
