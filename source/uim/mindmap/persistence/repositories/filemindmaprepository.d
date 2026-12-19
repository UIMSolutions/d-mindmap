/// File-system backed repositories (one JSON file per aggregate).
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

final class FileProjectRepository : DocumentProjectRepository
{
    this(string directory)
    {
        super(new FileDocumentStorage(directory));
    }
}

final class FilePersonRepository : DocumentPersonRepository
{
    this(string directory)
    {
        super(new FileDocumentStorage(directory));
    }
}
