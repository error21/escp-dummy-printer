using System;
using System.IO;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using EscPosDummyPrinter.CrossCutting;
using EscPosDummyPrinter.Models;

namespace EscPosDummyPrinter.Tests.UnitTests
{
    [TestClass]
    public class ConfigurationManagerTests
    {
        private ConfigurationManager _configManager;
        private string _testConfigPath;

        [TestInitialize]
        public void Setup()
        {
            _configManager = new ConfigurationManager();
            _testConfigPath = Path.GetTempFileName();
        }

        [TestMethod]
        public void LoadConfiguration_WithValidConfigFile_LoadsCorrectly()
        {
            // Arrange
            var yamlContent = @"
network:
  port: 9100
  bindAddress: 127.0.0.1
  maxConnections: 10

output:
  outputDirectory: C:\test\out
  saveRawData: true
  pdf:
    pageWidthMm: 80.0
    marginMm: 5.0
    fontFamily: MS Gothic
    fontSize: 9.0
    columnsPerLine: 42

logging:
  logDirectory: C:\test\logs
  logLevel: Debug
  enableConsoleOutput: true
  maxLogFileSizeMB: 10

encoding:
  defaultEncoding: cp932
  detectionOrder:
    - cp932
    - utf-8
";
            File.WriteAllText(_testConfigPath, yamlContent);

            // Act
            var settings = _configManager.LoadConfiguration(_testConfigPath);

            // Assert
            Assert.IsNotNull(settings);
            Assert.AreEqual(9100, settings.Network.Port);
            Assert.AreEqual("127.0.0.1", settings.Network.BindAddress);
            Assert.AreEqual(10, settings.Network.MaxConnections);
            Assert.AreEqual(@"C:\test\out", settings.Output.OutputDirectory);
            Assert.IsTrue(settings.Output.SaveRawData);
            Assert.AreEqual(80.0f, settings.Output.Pdf.PageWidthMm);
            Assert.AreEqual(@"C:\test\logs", settings.Logging.LogDirectory);
            Assert.AreEqual("Debug", settings.Logging.LogLevel);
            Assert.AreEqual("cp932", settings.Encoding.DefaultEncoding);
        }

        [TestMethod]
        public void LoadConfiguration_WithNonExistentFile_CreatesDefaultConfig()
        {
            // Arrange
            var nonExistentPath = Path.Combine(Path.GetTempPath(), "nonexistent_config.yml");
            if (File.Exists(nonExistentPath))
                File.Delete(nonExistentPath);

            // Act
            var settings = _configManager.LoadConfiguration(nonExistentPath);

            // Assert
            Assert.IsNotNull(settings);
            Assert.AreEqual(9100, settings.Network.Port);
            Assert.AreEqual("127.0.0.1", settings.Network.BindAddress);
            Assert.AreEqual(10, settings.Network.MaxConnections);

            // ファイルが作成されていることを確認
            Assert.IsTrue(File.Exists(nonExistentPath));

            // クリーンアップ
            File.Delete(nonExistentPath);
        }

        [TestMethod]
        public void LoadConfiguration_WithMalformedYaml_ReturnsDefault()
        {
            // Arrange
            var malformedYaml = @"
network:
  port: not_a_number
  invalid_yaml: [unclosed_bracket
logging:
  - invalid_structure
";
            File.WriteAllText(_testConfigPath, malformedYaml);

            // Act
            var settings = _configManager.LoadConfiguration(_testConfigPath);

            // Assert
            Assert.IsNotNull(settings);
            // デフォルト値が返されることを確認
            Assert.AreEqual(9100, settings.Network.Port);
        }

        [TestMethod]
        public void SaveConfiguration_WithValidSettings_SavesCorrectly()
        {
            // Arrange
            var settings = new AppSettings
            {
                Network = new NetworkSettings
                {
                    Port = 8080,
                    BindAddress = "0.0.0.0",
                    MaxConnections = 5
                },
                Output = new OutputSettings
                {
                    OutputDirectory = @"C:\custom\out",
                    SaveRawData = true
                }
            };

            // Act
            _configManager.SaveConfiguration(settings, _testConfigPath);

            // Assert
            Assert.IsTrue(File.Exists(_testConfigPath));
            var content = File.ReadAllText(_testConfigPath);
            Assert.IsTrue(content.Contains("port: 8080"));
            Assert.IsTrue(content.Contains("bindAddress: 0.0.0.0"));
            Assert.IsTrue(content.Contains("maxConnections: 5"));
        }

        [TestMethod]
        public void GetDefault_ReturnsValidDefaultSettings()
        {
            // Act
            var defaultSettings = _configManager.GetDefault();

            // Assert
            Assert.IsNotNull(defaultSettings);
            Assert.IsNotNull(defaultSettings.Network);
            Assert.IsNotNull(defaultSettings.Output);
            Assert.IsNotNull(defaultSettings.Logging);
            Assert.IsNotNull(defaultSettings.Encoding);
            Assert.IsNotNull(defaultSettings.Output.Pdf);

            // デフォルト値の確認
            Assert.AreEqual(9100, defaultSettings.Network.Port);
            Assert.AreEqual("127.0.0.1", defaultSettings.Network.BindAddress);
            Assert.AreEqual(10, defaultSettings.Network.MaxConnections);
            Assert.AreEqual(@"C:\out", defaultSettings.Output.OutputDirectory);
            Assert.IsFalse(defaultSettings.Output.SaveRawData);
            Assert.AreEqual(80.0f, defaultSettings.Output.Pdf.PageWidthMm);
            Assert.AreEqual(5.0f, defaultSettings.Output.Pdf.MarginMm);
            Assert.AreEqual("IPAexGothic", defaultSettings.Output.Pdf.FontFamily);
            Assert.AreEqual(9.0f, defaultSettings.Output.Pdf.FontSize);
            Assert.AreEqual(42, defaultSettings.Output.Pdf.ColumnsPerLine);
        }

        [TestMethod]
        public void LoadConfiguration_WithPartialConfig_FillsMissingValues()
        {
            // Arrange
            var partialYaml = @"
network:
  port: 8080
logging:
  logLevel: Error
";
            File.WriteAllText(_testConfigPath, partialYaml);

            // Act
            var settings = _configManager.LoadConfiguration(_testConfigPath);

            // Assert
            Assert.IsNotNull(settings);
            Assert.AreEqual(8080, settings.Network.Port); // 設定された値
            Assert.AreEqual("127.0.0.1", settings.Network.BindAddress); // デフォルト値
            Assert.AreEqual("Error", settings.Logging.LogLevel); // 設定された値
            Assert.IsTrue(settings.Logging.EnableConsoleOutput); // デフォルト値
        }

        [TestMethod]
        public void LoadConfiguration_WithInvalidPortNumber_UsesDefault()
        {
            // Arrange
            var yamlWithInvalidPort = @"
network:
  port: 99999 # 無効なポート番号
";
            File.WriteAllText(_testConfigPath, yamlWithInvalidPort);

            // Act & Assert - この場合はYAMLの解析自体は成功するが、
            // 実装によっては検証でデフォルト値に戻される可能性がある
            var settings = _configManager.LoadConfiguration(_testConfigPath);
            Assert.IsNotNull(settings);
            // ポート番号が有効な範囲内であることを確認
            Assert.IsTrue(settings.Network.Port >= 1024 && settings.Network.Port <= 65535);
        }

        [TestMethod]
        public void LoadConfiguration_RoundTrip_PreservesData()
        {
            // Arrange
            var originalSettings = new AppSettings
            {
                Network = new NetworkSettings
                {
                    Port = 8080,
                    BindAddress = "192.168.1.100",
                    MaxConnections = 15,
                    ConnectionTimeoutMs = 60000
                },
                Output = new OutputSettings
                {
                    OutputDirectory = @"C:\custom\receipts",
                    SaveRawData = true,
                    Pdf = new PdfSettings
                    {
                        PageWidthMm = 58.0f,
                        MarginMm = 3.0f,
                        FontFamily = "Consolas",
                        FontSize = 8.0f,
                        ColumnsPerLine = 32
                    }
                }
            };

            // Act
            _configManager.SaveConfiguration(originalSettings, _testConfigPath);
            var loadedSettings = _configManager.LoadConfiguration(_testConfigPath);

            // Assert
            Assert.IsNotNull(loadedSettings);
            Assert.AreEqual(originalSettings.Network.Port, loadedSettings.Network.Port);
            Assert.AreEqual(originalSettings.Network.BindAddress, loadedSettings.Network.BindAddress);
            Assert.AreEqual(originalSettings.Network.MaxConnections, loadedSettings.Network.MaxConnections);
            Assert.AreEqual(originalSettings.Output.OutputDirectory, loadedSettings.Output.OutputDirectory);
            Assert.AreEqual(originalSettings.Output.SaveRawData, loadedSettings.Output.SaveRawData);
            Assert.AreEqual(originalSettings.Output.Pdf.PageWidthMm, loadedSettings.Output.Pdf.PageWidthMm);
            Assert.AreEqual(originalSettings.Output.Pdf.FontFamily, loadedSettings.Output.Pdf.FontFamily);
        }

        [TestCleanup]
        public void Cleanup()
        {
            if (File.Exists(_testConfigPath))
            {
                File.Delete(_testConfigPath);
            }
            _configManager = null;
        }
    }
}