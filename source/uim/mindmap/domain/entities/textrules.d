/// Shared text validation rules of the domain entities.
module uim.mindmap.domain.entities.textrules;

import std.string : strip;
import std.utf : count;

import uim.mindmap.domain.exceptions;

enum size_t maxTitleLength = 200;
enum size_t maxNodeTextLength = 1000;
enum size_t maxDescriptionLength = 20_000;
enum size_t maxNameLength = 200;

/// Trims `text`; throws `emptyKey` if it is empty and `tooLongKey` if it exceeds `maxLength` characters.
string requireText(string text, size_t maxLength, string emptyKey, string tooLongKey) @safe
{
    auto t = text.strip;
    if (t.length == 0)
        throw new ValidationException(emptyKey);
    if (t.count > maxLength)
        throw new ValidationException(tooLongKey);
    return t;
}

/// Optional multi-line text (descriptions): trims, normalises line breaks, may be empty.
string optionalText(string text, size_t maxLength, string tooLongKey) @safe
{
    import std.string : replace;

    auto t = text.replace("\r\n", "\n").replace("\r", "\n").strip;
    if (t.count > maxLength)
        throw new ValidationException(tooLongKey);
    return t;
}

unittest
{
    assert(requireText("  a ", 5, "e", "l") == "a");
    bool thrown;
    try requireText("  ", 5, "e", "l");
    catch (ValidationException e) thrown = e.key == "e";
    assert(thrown);
    assert(optionalText(" x\r\ny ", 10, "l") == "x\ny");
}
