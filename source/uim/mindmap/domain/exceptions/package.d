/// Business exceptions of the mindmap domain.
///
/// Exceptions carry a message *key* (e.g. `err.titleEmpty`) plus arguments instead of
/// a finished sentence, so that the presentation layer can render them in the user's
/// language (see `uim.mindmap.presentation.i18n`). `msg` contains key and arguments
/// for logs.
module uim.mindmap.domain.exceptions;

/// Base class for all business errors.
class DomainException : Exception
{
    /// Message key of the i18n catalog, `{0}`, `{1}` … are replaced by `args`.
    string key;
    string[] args;

    this(string key, string[] args = null, string file = __FILE__, size_t line = __LINE__) @safe pure nothrow
    {
        string m = key;
        foreach (a; args)
            m ~= " [" ~ a ~ "]";
        super(m, file, line);
        this.key = key;
        this.args = args;
    }
}

/// Input violates a business rule (maps to HTTP 400).
class ValidationException : DomainException
{
    this(string key, string[] args = null, string file = __FILE__, size_t line = __LINE__) @safe pure nothrow
    {
        super(key, args, file, line);
    }
}

/// Requested aggregate or entity does not exist (maps to HTTP 404).
class NotFoundException : DomainException
{
    this(string key, string[] args = null, string file = __FILE__, size_t line = __LINE__) @safe pure nothrow
    {
        super(key, args, file, line);
    }
}

/// Operation not allowed in the current state (maps to HTTP 409).
class InvalidOperationException : DomainException
{
    this(string key, string[] args = null, string file = __FILE__, size_t line = __LINE__) @safe pure nothrow
    {
        super(key, args, file, line);
    }
}

unittest
{
    auto e = new NotFoundException("err.nodeNotFound", ["42"]);
    assert(e.key == "err.nodeNotFound" && e.args == ["42"]);
    assert(e.msg == "err.nodeNotFound [42]");
}
