/// Request metrics and a ring buffer with the most recent requests.
module uim.mindmap.infrastructure.monitoring;

import core.time : Duration, MonoTime;
import std.datetime.systime : Clock;

struct RequestLogEntry
{
    string time;
    string method;
    string path;
    int status;
    long durationMicros;
}

struct MetricsSnapshot
{
    string startedAt;
    ulong requests;
    ulong clientErrors;
    ulong serverErrors;
    double avgDurationMs;
    RequestLogEntry[] recent;
}

final class RequestMetrics
{
    private
    {
        enum capacity = 100;
        string _startedAt;
        ulong _requests, _clientErrors, _serverErrors;
        long _totalMicros;
        RequestLogEntry[capacity] _ring;
        size_t _next, _filled;
    }

    this() @safe
    {
        _startedAt = Clock.currTime.toISOExtString;
    }

    void record(string method, string path, int status, Duration elapsed) @safe
    {
        _requests++;
        if (status >= 500) _serverErrors++;
        else if (status >= 400) _clientErrors++;
        auto micros = elapsed.total!"usecs";
        _totalMicros += micros;
        _ring[_next] = RequestLogEntry(Clock.currTime.toISOExtString, method, path, status, micros);
        _next = (_next + 1) % capacity;
        if (_filled < capacity) _filled++;
    }

    MetricsSnapshot snapshot() const @safe
    {
        MetricsSnapshot s;
        s.startedAt = _startedAt;
        s.requests = _requests;
        s.clientErrors = _clientErrors;
        s.serverErrors = _serverErrors;
        s.avgDurationMs = _requests ? _totalMicros / 1000.0 / _requests : 0;
        foreach (i; 0 .. _filled) // newest first
            s.recent ~= _ring[(_next + capacity - 1 - i) % capacity];
        return s;
    }
}

unittest
{
    import core.time : msecs;

    auto m = new RequestMetrics;
    m.record("GET", "/", 200, 2.msecs);
    m.record("GET", "/x", 404, 4.msecs);
    auto s = m.snapshot;
    assert(s.requests == 2 && s.clientErrors == 1);
    assert(s.recent[0].path == "/x");
}
