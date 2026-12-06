/// Business exceptions of the mindmap domain.
module uim.mindmap.domain.exceptions;

/// Base class for all business errors.
class DomainException : Exception
{
    this(string msg, string file = __FILE__, size_t line = __LINE__) @safe pure nothrow
    {
        super(msg, file, line);
    }
}

/// Input violates a business rule (maps to HTTP 400).
class ValidationException : DomainException
{
    this(string msg, string file = __FILE__, size_t line = __LINE__) @safe pure nothrow
    {
        super(msg, file, line);
    }
}

/// Requested aggregate or entity does not exist (maps to HTTP 404).
class NotFoundException : DomainException
{
    this(string msg, string file = __FILE__, size_t line = __LINE__) @safe pure nothrow
    {
        super(msg, file, line);
    }
}

/// Operation not allowed in the current state (maps to HTTP 409).
class InvalidOperationException : DomainException
{
    this(string msg, string file = __FILE__, size_t line = __LINE__) @safe pure nothrow
    {
        super(msg, file, line);
    }
}
