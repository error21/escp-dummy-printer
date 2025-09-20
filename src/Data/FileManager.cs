using System;
using System.IO;
using System.Threading.Tasks;
using EscPosDummyPrinter.Models;
using EscPosDummyPrinter.CrossCutting;

namespace EscPosDummyPrinter.Data
{
    public interface IFileManager
    {
        Task<string> SavePdfAsync(byte[] pdfData, string jobId);
        Task<string> SaveRawDataAsync(byte[] rawData, string jobId);
        void EnsureDirectoriesExist(OutputSettings settings);
        FileInfo GetFileInfo(string filePath);
        Task<bool> CleanupOldFilesAsync(OutputSettings settings, int keepDays = 30);
    }

    public class FileManager : IFileManager
    {
        private readonly ILogger _logger;

        public FileManager(ILogger logger)
        {
            _logger = logger ?? throw new ArgumentNullException(nameof(logger));
        }

        public async Task<string> SavePdfAsync(byte[] pdfData, string jobId)
        {
            try
            {
                var fileName = GeneratePdfFileName(jobId);
                var outputPath = Path.Combine(@"C:\out", fileName);

                EnsureDirectoryExists(Path.GetDirectoryName(outputPath));

                await Task.Run(() => File.WriteAllBytes(outputPath, pdfData));

                _logger.LogInfo($"PDFファイル保存完了",
                    jobId: jobId,
                    component: "FileManager",
                    properties: new System.Collections.Generic.Dictionary<string, object>
                    {
                        { "OutputPath", outputPath },
                        { "FileSize", pdfData.Length }
                    });

                return outputPath;
            }
            catch (Exception ex)
            {
                _logger.LogError("PDFファイル保存エラー", ex, jobId: jobId, component: "FileManager");
                throw;
            }
        }

        public async Task<string> SaveRawDataAsync(byte[] rawData, string jobId)
        {
            try
            {
                var fileName = GenerateRawDataFileName(jobId);
                var outputPath = Path.Combine(@"C:\out", fileName);

                EnsureDirectoryExists(Path.GetDirectoryName(outputPath));

                await Task.Run(() => File.WriteAllBytes(outputPath, rawData));

                _logger.LogInfo($"RAWデータファイル保存完了",
                    jobId: jobId,
                    component: "FileManager",
                    properties: new System.Collections.Generic.Dictionary<string, object>
                    {
                        { "OutputPath", outputPath },
                        { "FileSize", rawData.Length }
                    });

                return outputPath;
            }
            catch (Exception ex)
            {
                _logger.LogError("RAWデータファイル保存エラー", ex, jobId: jobId, component: "FileManager");
                throw;
            }
        }

        public void EnsureDirectoriesExist(OutputSettings settings)
        {
            try
            {
                EnsureDirectoryExists(settings.OutputDirectory);

                _logger.LogInfo($"出力ディレクトリ確認完了: {settings.OutputDirectory}", component: "FileManager");
            }
            catch (Exception ex)
            {
                _logger.LogError("ディレクトリ作成エラー", ex, component: "FileManager");
                throw;
            }
        }

        public FileInfo GetFileInfo(string filePath)
        {
            try
            {
                if (File.Exists(filePath))
                {
                    return new FileInfo(filePath);
                }
                return null;
            }
            catch (Exception ex)
            {
                _logger.LogError($"ファイル情報取得エラー: {filePath}", ex, component: "FileManager");
                return null;
            }
        }

        public async Task<bool> CleanupOldFilesAsync(OutputSettings settings, int keepDays = 30)
        {
            try
            {
                var cutoffDate = DateTime.Now.AddDays(-keepDays);
                var outputDirectory = settings.OutputDirectory;

                if (!Directory.Exists(outputDirectory))
                {
                    return true;
                }

                var files = Directory.GetFiles(outputDirectory, "*.*");
                int deletedCount = 0;

                foreach (var file in files)
                {
                    try
                    {
                        var fileInfo = new FileInfo(file);
                        if (fileInfo.CreationTime < cutoffDate)
                        {
                            File.Delete(file);
                            deletedCount++;
                        }
                    }
                    catch (Exception ex)
                    {
                        _logger.LogWarning($"ファイル削除エラー: {file}", ex, component: "FileManager");
                    }
                }

                _logger.LogInfo($"古いファイルのクリーンアップ完了: {deletedCount}件削除",
                    component: "FileManager",
                    properties: new System.Collections.Generic.Dictionary<string, object>
                    {
                        { "DeletedCount", deletedCount },
                        { "CutoffDate", cutoffDate },
                        { "KeepDays", keepDays }
                    });

                return true;
            }
            catch (Exception ex)
            {
                _logger.LogError("ファイルクリーンアップエラー", ex, component: "FileManager");
                return false;
            }
        }

        private string GeneratePdfFileName(string jobId)
        {
            var timestamp = DateTime.Now.ToString("yyyyMMdd-HHmmss");
            return $"receipt-{timestamp}-{jobId}.pdf";
        }

        private string GenerateRawDataFileName(string jobId)
        {
            var timestamp = DateTime.Now.ToString("yyyyMMdd-HHmmss");
            return $"raw-{timestamp}-{jobId}.bin";
        }

        private void EnsureDirectoryExists(string directoryPath)
        {
            if (!Directory.Exists(directoryPath))
            {
                Directory.CreateDirectory(directoryPath);
                _logger.LogDebug($"ディレクトリ作成: {directoryPath}", component: "FileManager");
            }
        }

        public async Task<long> GetDirectorySizeAsync(string directoryPath)
        {
            try
            {
                if (!Directory.Exists(directoryPath))
                    return 0;

                var files = Directory.GetFiles(directoryPath, "*.*", SearchOption.AllDirectories);
                long totalSize = 0;

                foreach (var file in files)
                {
                    var fileInfo = new FileInfo(file);
                    totalSize += fileInfo.Length;
                }

                return totalSize;
            }
            catch (Exception ex)
            {
                _logger.LogError($"ディレクトリサイズ計算エラー: {directoryPath}", ex, component: "FileManager");
                return 0;
            }
        }

        public async Task<DirectoryStatistics> GetDirectoryStatisticsAsync(string directoryPath)
        {
            try
            {
                if (!Directory.Exists(directoryPath))
                {
                    return new DirectoryStatistics();
                }

                var files = Directory.GetFiles(directoryPath, "*.*", SearchOption.TopDirectoryOnly);
                var stats = new DirectoryStatistics
                {
                    TotalFiles = files.Length,
                    LastUpdated = DateTime.Now
                };

                foreach (var file in files)
                {
                    var fileInfo = new FileInfo(file);
                    stats.TotalSize += fileInfo.Length;

                    if (file.EndsWith(".pdf", StringComparison.OrdinalIgnoreCase))
                    {
                        stats.PdfFiles++;
                    }
                    else if (file.EndsWith(".bin", StringComparison.OrdinalIgnoreCase))
                    {
                        stats.RawFiles++;
                    }
                }

                return stats;
            }
            catch (Exception ex)
            {
                _logger.LogError($"ディレクトリ統計エラー: {directoryPath}", ex, component: "FileManager");
                return new DirectoryStatistics();
            }
        }
    }

    public class DirectoryStatistics
    {
        public int TotalFiles { get; set; }
        public long TotalSize { get; set; }
        public int PdfFiles { get; set; }
        public int RawFiles { get; set; }
        public DateTime LastUpdated { get; set; }

        public string FormattedSize
        {
            get
            {
                if (TotalSize < 1024) return $"{TotalSize} B";
                if (TotalSize < 1024 * 1024) return $"{TotalSize / 1024.0:F1} KB";
                if (TotalSize < 1024 * 1024 * 1024) return $"{TotalSize / (1024.0 * 1024):F1} MB";
                return $"{TotalSize / (1024.0 * 1024 * 1024):F1} GB";
            }
        }
    }
}