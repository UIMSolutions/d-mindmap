/// Health & metrics endpoints.
module uim.mindmap.presentation.http.healthcontroller;

import vibe.data.json : Json;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;

import uim.mindmap.infrastructure.monitoring;
import uim.mindmap.infrastructure.workers;

final class HealthController
{
    private
    {
        RequestMetrics _metrics;
        InProcessEventBus _bus;
        string _storageKind;
    }

    this(RequestMetrics metrics, InProcessEventBus bus, string storageKind)
    {
        _metrics = metrics;
        _bus = bus;
        _storageKind = storageKind;
    }

    void register(URLRouter router) @safe
    {
        router.get("/health", &health);
        router.get("/api/v1/metrics", &metrics);
    }

private @trusted:
    void health(HTTPServerRequest req, HTTPServerResponse res)
    {
        res.writeJsonBody(Json(["status": Json("UP"), "storage": Json(_storageKind),
                "liveSubscribers": Json(_bus.subscriberCount)]));
    }

    void metrics(HTTPServerRequest req, HTTPServerResponse res)
    {
        res.writeJsonBody(_metrics.snapshot);
    }
}
