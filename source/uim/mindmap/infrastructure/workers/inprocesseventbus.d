/// In-process implementation of IMindmapEventPublisher.
/// Subscribers (e.g. Server-Sent-Event connections) get a queue and a signal.
module uim.mindmap.infrastructure.workers.inprocesseventbus;

import std.algorithm : remove;
import vibe.core.sync : createManualEvent, LocalManualEvent;
import vibe.data.json : Json;

import uim.mindmap.ports.messaging;

final class EventSubscription
{
    string mindmapId; // "*" = all maps
    string[] queue;   // JSON-encoded events
    LocalManualEvent signal;

    this(string mindmapId) @safe
    {
        this.mindmapId = mindmapId;
        signal = createManualEvent();
    }

    /// Returns and clears pending events.
    string[] drain() @safe nothrow
    {
        auto items = queue;
        queue = null;
        return items;
    }
}

final class InProcessEventBus : IMindmapEventPublisher
{
    private EventSubscription[] _subscriptions;

    EventSubscription subscribe(string mindmapId) @safe
    {
        auto s = new EventSubscription(mindmapId);
        _subscriptions ~= s;
        return s;
    }

    void unsubscribe(EventSubscription s) @trusted
    {
        _subscriptions = _subscriptions.remove!(x => x is s);
    }

    void publish(string mindmapId, string kind, string version_)
    {
        auto payload = Json(["mindmapId": Json(mindmapId), "kind": Json(kind),
                "version": Json(version_)]).toString;
        foreach (s; _subscriptions)
            if (s.mindmapId == mindmapId || s.mindmapId == "*")
            {
                s.queue ~= payload;
                s.signal.emit();
            }
    }

    size_t subscriberCount() const @safe
    {
        return _subscriptions.length;
    }
}
