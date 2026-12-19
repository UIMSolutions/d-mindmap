/// Maps domain/application exceptions to HTTP status codes and JSON bodies.
module uim.mindmap.presentation.http.errorhandling;

import vibe.core.log : logError;
import vibe.data.json : Json, JSONException;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.http.status : HTTPStatus;

import uim.mindmap.domain.exceptions;
import uim.mindmap.presentation.i18n;

int statusFor(Throwable e) @safe nothrow
{
    if (cast(NotFoundException) e) return HTTPStatus.notFound;
    if (cast(ValidationException) e) return HTTPStatus.badRequest;
    if (cast(InvalidOperationException) e) return HTTPStatus.conflict;
    if (cast(JSONException) e) return HTTPStatus.badRequest;
    return HTTPStatus.internalServerError;
}

/// User-facing, translated message for an exception (internal errors are not leaked).
string userMessage(Translator t, Throwable e) @trusted
{
    auto status = statusFor(e);
    if (status >= 500)
        return t("err.internal");
    if (cast(JSONException) e)
        return t("err.badRequest", e.msg);
    return t.error(e);
}

/// Runs `action` and converts any exception into a JSON error response
/// (`error`: translated message, `key`: message key for clients, `status`).
void withJsonErrors(scope HTTPServerRequest req, HTTPServerResponse res, scope void delegate() action) @trusted
{
    try
        action();
    catch (Exception e)
    {
        auto status = statusFor(e);
        if (status >= 500)
            logError("Unerwarteter Fehler: %s", e.toString);
        auto j = Json(["error": Json(userMessage(translatorFor(req), e)), "status": Json(status)]);
        if (auto d = cast(DomainException) e)
            j["key"] = d.key;
        res.writeJsonBody(j, status);
    }
}
