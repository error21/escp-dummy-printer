using System;

namespace EscPosDummyPrinter.Models
{
    public class PdfGenerationResult
    {
        public bool Success { get; set; }
        public string OutputFilePath { get; set; }
        public Exception Error { get; set; }
        public long FileSizeBytes { get; set; }
        public int PageCount { get; set; }
        public TimeSpan ProcessingTime { get; set; }
        public string Message { get; set; }

        public static PdfGenerationResult CreateSuccess(string filePath, long fileSize, int pageCount, TimeSpan processingTime)
        {
            return new PdfGenerationResult
            {
                Success = true,
                OutputFilePath = filePath,
                FileSizeBytes = fileSize,
                PageCount = pageCount,
                ProcessingTime = processingTime,
                Message = "PDF生成成功"
            };
        }

        public static PdfGenerationResult CreateFailure(Exception error, string message = null)
        {
            return new PdfGenerationResult
            {
                Success = false,
                Error = error,
                Message = message ?? error?.Message ?? "PDF生成失敗"
            };
        }
    }
}