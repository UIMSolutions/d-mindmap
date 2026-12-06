# UML

## Komponenten

```mermaid
flowchart LR
    subgraph Client["Browser / WebView"]
        UI["Übersicht (Diet + tabler + htmx)"]
        ED["Editor (SVG + Canvas)"]
    end
    subgraph Presentation
        WEB[WebController]
        API[MindmapApiController]
        SSE[EventsController]
        HC[HealthController]
        CLI[CommandLine]
        WV[webview.runDesktop]
    end
    subgraph Ports
        PQ[[IMindmapQueries]]
        PC[[IMindmapCommands]]
        PE[[IMindmapExportService]]
        PI[[IMindmapImportService]]
        PX[[IExportFileStore]]
        PR[[IMindmapRepository]]
        PS[[IDocumentStorage]]
        PM[[IMindmapEventPublisher]]
    end
    subgraph Application
        QI[MindmapQueryInteractor]
        CI[MindmapCommandInteractor]
        EX[MindmapExportService]
        IM[MindmapImportService]
        IMP["Importer: Markdown / OPML / FreeMind / JSON → OutlineNode"]
    end
    subgraph Domain
        MM[Mindmap]
        MN[MindmapNode]
        LS[computeLayout]
    end
    subgraph Persistence
        DR[DocumentMindmapRepository]
        FS[FileDocumentStorage]
        MS[MemoryDocumentStorage]
        FX[FileExportStore]
    end
    subgraph Infrastructure
        BUS[InProcessEventBus]
        CFG[AppConfig]
        MET[RequestMetrics]
    end

    UI --> WEB
    ED --> API
    ED --> SSE
    WEB --> PQ & PC & PE & PI
    API --> PQ & PC & PE & PI
    IM -.implements.-> PI
    IM --> IMP
    IM --> PR & PM
    EX --> PX
    FX -.implements.-> PX
    QI -.implements.-> PQ
    CI -.implements.-> PC
    EX -.implements.-> PE
    CI --> PR & PM
    QI --> PR
    EX --> PR
    CI --> MM & LS
    MM --> MN
    DR -.implements.-> PR
    DR --> PS
    FS -.implements.-> PS
    MS -.implements.-> PS
    BUS -.implements.-> PM
    SSE --> BUS
    HC --> MET
```

## Klassen (Domain & Application)

```mermaid
classDiagram
    class Mindmap {
        -MindmapId id
        -string title
        -MindmapNode[] nodes
        -SysTime createdAt
        -SysTime updatedAt
        +rename(title, now)
        +addChild(parentId, text, position, now) MindmapNode
        +changeNodeText(id, text, now)
        +changeNodeColor(id, color, wholeBranch, now)
        +changeNodeShape(id, shape, now)
        +setCollapsed(id, collapsed, now)
        +moveNode(id, position, now)
        +reparent(id, newParentId, now)
        +removeNode(id, now)
        +applyPositions(positions, now)
        +subtreeIds(id) NodeId[]
        +restore(...)$ Mindmap
    }
    class MindmapNode {
        +NodeId id
        +NodeId parentId
        +string text
        +Position position
        +NodeColor color
        +NodeShape shape
        +bool collapsed
    }
    class Position { +double x; +double y }
    class NodeColor { +hex() string; +parse(string)$ }
    class NodeShape { <<enumeration>> rounded rectangle pill ellipse }
    class LayoutKind { <<enumeration>> radial tree }
    class IMindmapCommands { <<interface>> }
    class IMindmapQueries { <<interface>> }
    class IMindmapRepository { <<interface>> +findById() +findAll() +save() +remove() }
    class MindmapCommandInteractor
    class MindmapQueryInteractor

    Mindmap "1" *-- "1..*" MindmapNode
    MindmapNode --> Position
    MindmapNode --> NodeColor
    MindmapNode --> NodeShape
    MindmapCommandInteractor ..|> IMindmapCommands
    MindmapQueryInteractor ..|> IMindmapQueries
    MindmapCommandInteractor --> IMindmapRepository
    MindmapQueryInteractor --> IMindmapRepository
```

## Sequenz: Knoten hinzufügen

```mermaid
sequenceDiagram
    actor U as Benutzer
    participant E as Editor (JS)
    participant A as MindmapApiController
    participant C as MindmapCommandInteractor
    participant M as Mindmap
    participant R as IMindmapRepository
    participant B as InProcessEventBus
    U->>E: Tab
    E->>A: POST /api/v1/mindmaps/:id/nodes
    A->>C: addNode(id, request)
    C->>R: findById(id)
    C->>M: addChild(parentId, text, pos, now)
    C->>R: save(mindmap)
    C->>B: publish(id, "changed", version)
    B-->>E: SSE (andere Editoren laden neu)
    C-->>A: MindmapDto
    A-->>E: 201 + JSON
    E->>E: render() SVG + Minimap (Canvas), Inline-Editor öffnen
```

## Sequenz: Import als Teilbaum

```mermaid
sequenceDiagram
    actor U as Benutzer
    participant E as Editor (JS)
    participant A as MindmapApiController
    participant I as MindmapImportService
    participant P as Importer
    participant M as Mindmap
    participant L as computeBranchLayout
    U->>E: Import → Datei wählen
    E->>A: POST /api/v1/mindmaps/:id/import {parentId, fileName, content}
    A->>I: importInto(id, request)
    I->>P: detectImportFormat + parseImport → OutlineNode
    I->>M: addChild(...) rekursiv
    I->>L: Positionen für den neuen Ast (freier Bereich)
    I->>M: applyPositions
    I-->>A: MindmapDto
    A-->>E: JSON → render(), Toast
```
