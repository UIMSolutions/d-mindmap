/// Markdown / indented plain text → outline.
/// `# H1` is the root, `##`… headings nest, bullets (`-`, `*`, `+`, `1.`) and plain
/// lines nest by indentation (tab = 4 spaces).
module uim.mindmap.application.services.importers.markdownimporter;

import std.algorithm : startsWith;
import std.regex : ctRegex, matchFirst;
import std.string : lineSplitter, strip, stripLeft;

import uim.mindmap.application.services.importers.outline;

OutlineNode parseMarkdown(string content) @safe
{
    auto root = new OutlineNode("");
    bool rootFromHeading;

    struct Level { size_t key; OutlineNode node; }
    Level[] headings; // key = heading level
    Level[] bullets;  // key = indentation
    OutlineNode section = root;
    bool inFence;

    enum headingRe = ctRegex!`^(#{1,6})\s+(.*?)\s*#*\s*$`;
    enum bulletRe = ctRegex!`^(?:[-*+]|\d+[.)])\s+(.*)$`;
    enum checkboxRe = ctRegex!`^\[[ xX]\]\s+(.*)$`;

    foreach (rawLine; content.lineSplitter)
    {
        auto trimmed = rawLine.strip;
        if (trimmed.startsWith("```") || trimmed.startsWith("~~~"))
        {
            inFence = !inFence;
            continue;
        }
        if (inFence || trimmed.length == 0 || trimmed == "---" || trimmed == "***" || trimmed == "___")
            continue;

        size_t indent;
        foreach (ch; rawLine)
        {
            if (ch == ' ') indent++;
            else if (ch == '\t') indent += 4;
            else break;
        }

        if (auto h = matchFirst(trimmed, headingRe))
        {
            auto level = h[1].length;
            auto text = normalizeText(h[2]);
            if (text.length == 0)
                continue;
            if (level == 1 && !rootFromHeading && root.children.length == 0)
            {
                root.text = text;
                rootFromHeading = true;
                section = root;
                headings = null;
                bullets = null;
                continue;
            }
            while (headings.length && headings[$ - 1].key >= level)
                headings = headings[0 .. $ - 1];
            auto parent = headings.length ? headings[$ - 1].node : root;
            auto node = parent.add(text);
            headings ~= Level(level, node);
            section = node;
            bullets = null;
            continue;
        }

        string text = trimmed;
        if (auto b = matchFirst(trimmed, bulletRe))
            text = b[1];
        if (auto c = matchFirst(text, checkboxRe))
            text = c[1];
        if (text.startsWith(">"))
            text = text[1 .. $].stripLeft;
        text = normalizeText(text);
        if (text.length == 0)
            continue;

        while (bullets.length && bullets[$ - 1].key >= indent)
            bullets = bullets[0 .. $ - 1];
        auto parent = bullets.length ? bullets[$ - 1].node : section;
        bullets ~= Level(indent, parent.add(text));
    }

    if (root.text.length == 0)
    {
        if (root.children.length == 1)
            return root.children[0];
        root.text = "Import";
    }
    return root;
}

unittest
{
    auto r = parseMarkdown("# Projekt\n\n## Ziele\n- Umsatz\n  - Q1\n  - Q2\n- Kosten\n## Team\n1. Anna\n2. [x] Ben\n");
    assert(r.text == "Projekt");
    assert(r.children.length == 2);
    assert(r.children[0].text == "Ziele" && r.children[0].children.length == 2);
    assert(r.children[0].children[0].children.length == 2);
    assert(r.children[1].children[1].text == "Ben");

    auto plain = parseMarkdown("Root\n\tA\n\t\tA1\n\tB\n");
    assert(plain.text == "Root" && plain.children.length == 2 && plain.children[0].children[0].text == "A1");

    auto multi = parseMarkdown("- a\n- b\n");
    assert(multi.text == "Import" && multi.children.length == 2);
}
