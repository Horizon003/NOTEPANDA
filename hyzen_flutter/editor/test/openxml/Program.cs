using DocumentFormat.OpenXml;
using DocumentFormat.OpenXml.Packaging;
using DocumentFormat.OpenXml.Validation;
using System.Text.Json;
using System.IO.Compression;

if (args.Length == 0)
{
    Console.Error.WriteLine("Pass the paths of the DOCX and PPTX files to validate.");
    return 2;
}

var validator = new OpenXmlValidator(FileFormatVersions.Office2019);
var failed = false;
foreach (var path in args)
{
    var file = Path.GetFileName(path);
    try
    {
        using OpenXmlPackage package = Path.GetExtension(file).ToLowerInvariant() switch
        {
            ".docx" => WordprocessingDocument.Open(path, false),
            ".pptx" => PresentationDocument.Open(path, false),
            _ => throw new ArgumentException("Only DOCX and PPTX files are supported.")
        };
        var errors = new List<object>();
        void Check(OpenXmlPackage doc, string? embedded = null)
        {
            errors.AddRange(validator.Validate(doc).Select(item => new
            {
                embedded,
                part = item.Part?.Uri.OriginalString,
                location = item.Path?.XPath,
                code = item.Id,
                message = item.Description
            }));
        }
        Check(package);
        // A presentation can pass while the workbook behind an editable
        // chart fails. Validate each nested package in its own context.
        var workbooks = 0;
        if (package is PresentationDocument)
        {
            using var archive = ZipFile.OpenRead(path);
            foreach (var entry in archive.Entries.Where(e => e.Name.EndsWith(".xlsx", StringComparison.OrdinalIgnoreCase)))
            {
                using var copy = new MemoryStream();
                using (var stream = entry.Open()) stream.CopyTo(copy);
                copy.Position = 0;
                using var workbook = SpreadsheetDocument.Open(copy, false);
                Check(workbook, entry.FullName);
                ++workbooks;
            }
        }
        Console.WriteLine(JsonSerializer.Serialize(new { file, workbooks, errors }));
        failed |= errors.Count > 0;
    }
    catch (Exception ex)
    {
        failed = true;
        Console.WriteLine(JsonSerializer.Serialize(new { file, error = ex.Message }));
    }
}
return failed ? 1 : 0;
