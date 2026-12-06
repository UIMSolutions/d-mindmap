/// Driven port: publishing of domain events (used for live sync between open editors).
module uim.mindmap.ports.messaging;

interface IMindmapEventPublisher
{
    /// `kind` is "changed" or "deleted"; `version_` is the map's updatedAt timestamp.
    void publish(string mindmapId, string kind, string version_);
}
