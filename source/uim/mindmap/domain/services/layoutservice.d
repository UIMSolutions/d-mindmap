/// Pure domain service computing automatic node layouts.
module uim.mindmap.domain.services.layoutservice;

import std.math : cos, sin, PI;

import uim.mindmap.domain.entities;
import uim.mindmap.domain.enumerations;
import uim.mindmap.domain.types;

struct LayoutOptions
{
    double ringDistance = 240;   // radial: distance between depth rings
    double columnWidth = 260;    // tree: horizontal distance between levels
    double rowHeight = 64;       // tree: vertical space per leaf
}

/// Number of leaves below (and including) each node of the subtree `startId`.
private size_t[NodeId] leafCounts(Mindmap map, NodeId startId) @safe
{
    size_t[NodeId] leaves;
    size_t countLeaves(NodeId id) @safe
    {
        auto children = map.childrenOf(id);
        size_t total = children.length == 0 ? 1 : 0;
        foreach (c; children)
            total += countLeaves(c.id);
        leaves[id] = total;
        return total;
    }

    countLeaves(startId);
    return leaves;
}

/// Computes positions for every node; does not mutate the mindmap.
Position[NodeId] computeLayout(Mindmap map, LayoutKind kind, LayoutOptions opts = LayoutOptions.init) @safe
{
    auto rootId = map.root.id;
    auto leaves = leafCounts(map, rootId);

    Position[NodeId] result;
    result[rootId] = Position(0, 0);

    final switch (kind)
    {
    case LayoutKind.radial:
        void placeRadial(NodeId id, size_t depth, double a0, double a1) @safe
        {
            double cursor = a0;
            foreach (child; map.childrenOf(id))
            {
                double span = (a1 - a0) * leaves[child.id] / leaves[id];
                double mid = cursor + span / 2;
                double r = opts.ringDistance * (depth + 1);
                result[child.id] = Position(r * cos(mid), r * sin(mid));
                placeRadial(child.id, depth + 1, cursor, cursor + span);
                cursor += span;
            }
        }

        placeRadial(rootId, 0, -PI / 2, 3 * PI / 2);
        break;

    case LayoutKind.tree:
        void placeTree(NodeId id, size_t depth, double side, double top) @safe
        {
            double cursor = top;
            foreach (child; map.childrenOf(id))
            {
                double height = leaves[child.id] * opts.rowHeight;
                result[child.id] = Position(side * opts.columnWidth * (depth + 1), cursor + height / 2);
                placeTree(child.id, depth + 1, side, cursor);
                cursor += height;
            }
        }

        // balance first-level branches: alternate right / left
        auto firstLevel = map.childrenOf(rootId);
        MindmapNode[][2] sides;
        foreach (i, c; firstLevel)
            sides[i % 2] ~= c;
        foreach (s, branch; sides)
        {
            double side = s == 0 ? 1 : -1;
            size_t total;
            foreach (c; branch)
                total += leaves[c.id];
            double cursor = -(total * opts.rowHeight) / 2;
            foreach (c; branch)
            {
                double height = leaves[c.id] * opts.rowHeight;
                result[c.id] = Position(side * opts.columnWidth, cursor + height / 2);
                placeTree(c.id, 1, side, cursor);
                cursor += height;
            }
        }
        break;
    }
    return result;
}

/// Lays out a (newly grafted) branch: `nodeId` is placed beside its parent, below
/// existing siblings on the same side, its descendants as a tree growing outwards.
/// Returns positions for the branch only; the rest of the map keeps its positions.
Position[NodeId] computeBranchLayout(Mindmap map, NodeId nodeId, LayoutOptions opts = LayoutOptions.init) @safe
{
    auto node = map.node(nodeId);
    if (node.isRoot)
        return computeLayout(map, LayoutKind.radial, opts);
    auto parent = map.node(node.parentId);
    auto root = map.root;
    auto siblings = map.childrenOf(parent.id);

    double side;
    if (parent.isRoot)
    {
        size_t right, left;
        foreach (s; siblings)
            if (s.id != nodeId)
                (s.position.x >= root.position.x ? right : left)++;
        side = right <= left ? 1 : -1;
    }
    else
        side = parent.position.x >= root.position.x ? 1 : -1;

    auto leaves = leafCounts(map, nodeId);
    double height = leaves[nodeId] * opts.rowHeight;

    // Free space: nodes outside the parent on that side (not part of the branch) are obstacles.
    import std.algorithm : canFind;

    auto branchIds = map.subtreeIds(nodeId);
    double minY = double.infinity, maxY = -double.infinity;
    foreach (n; map.nodes)
        if (!branchIds.canFind(n.id) && (n.position.x - parent.position.x) * side > opts.columnWidth / 2)
        {
            minY = n.position.y < minY ? n.position.y : minY;
            maxY = n.position.y > maxY ? n.position.y : maxY;
        }
    double centerY = parent.position.y;
    bool overlaps = maxY != -double.infinity
        && centerY - height / 2 < maxY + opts.rowHeight && centerY + height / 2 > minY - opts.rowHeight;
    if (overlaps)
        centerY = maxY + opts.rowHeight + height / 2;
    double baseX = parent.position.x + side * opts.columnWidth;

    Position[NodeId] result;
    result[nodeId] = Position(baseX, centerY);
    void place(NodeId id, size_t depth, double top) @safe
    {
        double cursor = top;
        foreach (child; map.childrenOf(id))
        {
            double h = leaves[child.id] * opts.rowHeight;
            result[child.id] = Position(baseX + side * opts.columnWidth * depth, cursor + h / 2);
            place(child.id, depth + 1, cursor);
            cursor += h;
        }
    }

    place(nodeId, 1, centerY - height / 2);
    return result;
}

unittest
{
    import std.datetime.systime : Clock;

    auto now = Clock.currTime;
    auto m = new Mindmap(MindmapId.generate(), "Root", now);
    auto a = m.addChild(m.root.id, "A", Position(0, 0), now);
    auto b = m.addChild(m.root.id, "B", Position(0, 0), now);
    m.addChild(a.id, "A1", Position(0, 0), now);

    foreach (kind; [LayoutKind.radial, LayoutKind.tree])
    {
        auto pos = computeLayout(m, kind);
        assert(pos.length == m.nodeCount);
    }
    auto tree = computeLayout(m, LayoutKind.tree);
    assert(tree[a.id].x > 0 && tree[b.id].x < 0, "branches are balanced left/right");
}

unittest
{
    import std.datetime.systime : Clock;

    auto now = Clock.currTime;
    auto m = new Mindmap(MindmapId.generate(), "Root", now);
    auto a = m.addChild(m.root.id, "A", Position(260, 0), now);
    auto b = m.addChild(m.root.id, "B", Position(0, 0), now);
    auto b1 = m.addChild(b.id, "B1", Position(0, 0), now);
    auto pos = computeBranchLayout(m, b.id);
    assert(pos.length == 2);
    assert(pos[b.id].x < 0, "new branch goes to the emptier (left) side");
    assert(pos[b1.id].x < pos[b.id].x, "children grow outwards");

    // a branch below a node with existing descendants must not overlap them
    m.addChild(a.id, "A1", Position(520, 0), now); // obstacle at the parent's height
    auto a2 = m.addChild(a.id, "A2", Position(520, 0), now);
    m.addChild(a2.id, "A2a", Position(780, 300), now);
    auto p2 = computeBranchLayout(m, a2.id);
    assert(p2[a2.id].y >= 64, "placed below the occupied area");
}
