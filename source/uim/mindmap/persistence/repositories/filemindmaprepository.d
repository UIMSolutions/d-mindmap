/// File-system backed mindmap repository (one JSON file per map).
module uim.mindmap.persistence.repositories.filemindmaprepository;

import uim.mindmap.persistence.repositories.documentmindmaprepository;
import uim.mindmap.persistence.storages.filedocumentstorage;

final class FileMindmapRepository : DocumentMindmapRepository
{
    this(string directory)
    {
        super(new FileDocumentStorage(directory));
    }
}
