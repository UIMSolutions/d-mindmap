/// Maps domain/application exceptions to HTTP status codes and JSON bodies.
module uim.mindmap.presentation.http.errorhandling;

import vibe.core.log : logError;
import vibe.data.json : Json, JSONException;
import vibe.http.server : HTTPServerResponse;
import vibe.http.status : HTTPStatus;

import uim.mindmap.domain.exceptions;

int statusFor(Throwable e) @safe nothrow
{
    if (cast(NotFoundException) e) return HTTPStatus.notFound;
    if (cast(ValidationException) e) return HTTPStatus.badRequest;
    if (cast(InvalidOperationException) e) return HTTPStatus.conflict;
    if (cast(JSONException) e) return HTTPStatus.badRequest;
    return HTTPStatus.internalServerError;
}

/// Runs `action` and converts any exception into a JSON error response.
void withJsonErrors(HTTPServerResponse res, scope void delegate() action) @trusted
{
    try
        action();
    catch (Exception e)
    {
        auto status = statusFor(e);
        if (status >= 500)
            logError("Unerwarteter Fehler: %s", e.toString);
        auto msg = status >= 500 ? "Interner Serverfehler" : e.msg;
        res.writeJsonBody(Json(["error": Json(msg), "status": Json(status)]), status);
    }
}
