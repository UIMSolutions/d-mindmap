/// Data every server-rendered page needs (title, active navigation entry, …).
module uim.mindmap.presentation.web.pageinfo;

import std.algorithm : canFind, startsWith;
import vibe.http.server : HTTPServerRequest;
import vibe.textfilter.urlencode : urlEncode;

struct PageInfo
{
    string title;
    /// Active navigation entry: "maps", "projects", "persons", "search", "help" or "".
    string nav;
    /// Current path including the query (for "back" redirects).
    string path;
    /// URL-encoded `path`, for `?back=` parameters.
    string backParam;
    /// Value of the global search field.
    string query;
}

PageInfo pageInfo(scope HTTPServerRequest req, string title, string nav, string query = "") @safe
{
    auto path = req.requestURI;
    return PageInfo(title, nav, path, urlEncode(path), query);
}

/// Only local paths are accepted as redirect targets (no open redirects).
string safeLocalPath(string target, string fallback = "/") @safe pure
{
    if (!target.startsWith("/") || target.startsWith("//") || target.canFind('\\')
        || target.canFind("\r") || target.canFind("\n"))
        return fallback;
    return target;
}

unittest
{
    assert(safeLocalPath("/projects?x=1") == "/projects?x=1");
    assert(safeLocalPath("//evil.example") == "/");
    assert(safeLocalPath("https://evil.example") == "/");
    assert(safeLocalPath("/\\evil") == "/");
}
