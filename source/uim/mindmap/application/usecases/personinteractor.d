/// Use cases for persons and their assignments to mindmap elements.
module uim.mindmap.application.usecases.personinteractor;

import std.algorithm : count, map, sort;
import std.array : array;
import std.datetime.systime : Clock, SysTime;
import std.uni : icmp;

import uim.mindmap.application.dtos;
import uim.mindmap.application.usecases.common;
import uim.mindmap.domain;
import uim.mindmap.ports;

final class PersonInteractor : IPersonUseCases
{
    private
    {
        IPersonRepository _persons;
        IMindmapRepository _maps;
        IMindmapEventPublisher _events;
        SysTime delegate() _clock;
    }

    this(IPersonRepository persons, IMindmapRepository maps, IMindmapEventPublisher events = null,
        SysTime delegate() clock = null)
    {
        _persons = persons;
        _maps = maps;
        _events = events;
        _clock = clock !is null ? clock : () => Clock.currTime;
    }

    PersonDto[] listPersons()
    {
        auto maps = _maps.findAll();
        auto list = _persons.findAll();
        list.sort!((a, b) => icmp(a.name, b.name) < 0);
        return list.map!(p => toDto(p, countAssignments(maps, p.id))).array;
    }

    PersonDto getPerson(string personId)
    {
        auto p = loadPersonOrThrow(_persons, personId);
        return toDto(p, countAssignments(_maps.findAll(), p.id));
    }

    PersonDto createPerson(SavePersonRequest request)
    {
        auto p = new Person(PersonId.generate(), request.name, request.email, request.role, _clock());
        _persons.save(p);
        return toDto(p, 0);
    }

    PersonDto updatePerson(string personId, SavePersonRequest request)
    {
        auto p = loadPersonOrThrow(_persons, personId);
        p.update(request.name, request.email, request.role, _clock());
        _persons.save(p);
        return getPerson(personId);
    }

    void deletePerson(string personId)
    {
        auto p = loadPersonOrThrow(_persons, personId);
        auto now = _clock();
        foreach (m; _maps.findAll())
            if (m.unassignPersonEverywhere(p.id, now))
            {
                _maps.save(m);
                if (_events !is null)
                    _events.publish(m.id.value, "changed", m.updatedAt.toISOExtString);
            }
        _persons.remove(p.id);
    }

    AssignmentDto[] assignmentsOf(string personId)
    {
        auto p = loadPersonOrThrow(_persons, personId);
        AssignmentDto[] result;
        foreach (m; _maps.findAll())
            foreach (n; m.nodes)
                if (n.isAssigned(p.id))
                    result ~= AssignmentDto(m.id.value, m.title, n.id.value, n.text);
        result.sort!((a, b) => icmp(a.mindmapTitle, b.mindmapTitle) < 0);
        return result;
    }

private:
    static size_t countAssignments(Mindmap[] maps, PersonId id)
    {
        size_t c;
        foreach (m; maps)
            c += m.nodes.count!(n => n.isAssigned(id));
        return c;
    }
}

unittest
{
    import uim.mindmap.persistence.repositories;

    auto maps = new MemoryMindmapRepository;
    auto uc = new PersonInteractor(new MemoryPersonRepository, maps);

    auto ada = uc.createPerson(SavePersonRequest("Ada Lovelace", "ada@example.org", "Dev"));
    assert(ada.initials == "AL");

    auto now = Clock.currTime;
    auto m = new Mindmap(MindmapId.generate(), "Plan", now);
    auto a = m.addChild(m.root.id, "Task", Position(1, 1), now);
    m.assignPersons(a.id, [PersonId(ada.id)], now);
    maps.save(m);

    assert(uc.getPerson(ada.id).assignmentCount == 1);
    assert(uc.assignmentsOf(ada.id)[0].nodeText == "Task");

    uc.deletePerson(ada.id);
    assert(uc.listPersons().length == 0);
    assert(maps.findById(m.id).node(a.id).assignees.length == 0, "assignments are removed");
}
