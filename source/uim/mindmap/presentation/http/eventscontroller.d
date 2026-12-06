/// Server-Sent Events endpoint: `/api/v1/mindmaps/:id/events` pushes change
/// notifications so several open editors (browser tabs / WebView) stay in sync.
module uim.mindmap.presentation.http.eventscontroller;

import core.time : seconds;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;

import uim.mindmap.infrastructure.workers;

final class EventsController
{
    private InProcessEventBus _bus;

    this(InProcessEventBus bus)
    {
        _bus = bus;
    }

    void register(URLRouter router) @safe
    {
        router.get("/api/v1/mindmaps/:id/events", &stream);
    }

private:
    void stream(HTTPServerRequest req, HTTPServerResponse res) @trusted
    {
        auto sub = _bus.subscribe(req.params["id"]);
        scope (exit) _bus.unsubscribe(sub);

        res.headers["Content-Type"] = "text/event-stream";
        res.headers["Cache-Control"] = "no-cache";
        res.headers["X-Accel-Buffering"] = "no";
        auto writer = res.bodyWriter;
        writer.write("retry: 3000\n\n");
        writer.flush();

        auto count = sub.signal.emitCount;
        try
        {
            while (true)
            {
                count = sub.signal.wait(15.seconds, count);
                auto events = sub.drain();
                if (events.length == 0)
                    writer.write(": keep-alive\n\n"); // detects closed connections
                foreach (e; events)
                    writer.write("data: " ~ e ~ "\n\n");
                writer.flush();
            }
        }
        catch (Exception)
        {
            // client disconnected
        }
    }
}
