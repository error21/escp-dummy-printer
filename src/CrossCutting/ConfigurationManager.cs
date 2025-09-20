using System;
using System.IO;
using YamlDotNet.Serialization;
using YamlDotNet.Serialization.NamingConventions;
using EscPosDummyPrinter.Models;

namespace EscPosDummyPrinter.CrossCutting
{
    public interface IConfigurationManager
    {
        AppSettings LoadConfiguration(string configPath = null);
        void SaveConfiguration(AppSettings settings, string configPath = null);
        AppSettings GetDefault();
    }

    public class ConfigurationManager : IConfigurationManager
    {
        private const string DefaultConfigFileName = "config.yml";
        private readonly IDeserializer _deserializer;
        private readonly ISerializer _serializer;

        public ConfigurationManager()
        {
            _deserializer = new DeserializerBuilder()
                .WithNamingConvention(CamelCaseNamingConvention.Instance)
                .IgnoreUnmatchedProperties()
                .Build();

            _serializer = new SerializerBuilder()
                .WithNamingConvention(CamelCaseNamingConvention.Instance)
                .Build();
        }

        public AppSettings LoadConfiguration(string configPath = null)
        {
            try
            {
                var path = configPath ?? DefaultConfigFileName;

                if (!File.Exists(path))
                {
                    var defaultSettings = GetDefault();
                    SaveConfiguration(defaultSettings, path);
                    return defaultSettings;
                }

                var yaml = File.ReadAllText(path);
                var settings = _deserializer.Deserialize<AppSettings>(yaml);

                return ValidateAndFixSettings(settings);
            }
            catch (Exception ex)
            {
                Console.WriteLine($"設定ファイル読み込みエラー: {ex.Message}");
                Console.WriteLine("デフォルト設定を使用します。");
                return GetDefault();
            }
        }

        public void SaveConfiguration(AppSettings settings, string configPath = null)
        {
            try
            {
                var path = configPath ?? DefaultConfigFileName;
                var yaml = _serializer.Serialize(settings);
                File.WriteAllText(path, yaml);
            }
            catch (Exception ex)
            {
                Console.WriteLine($"設定ファイル保存エラー: {ex.Message}");
                throw;
            }
        }

        public AppSettings GetDefault()
        {
            return new AppSettings();
        }

        private AppSettings ValidateAndFixSettings(AppSettings settings)
        {
            if (settings == null)
                return GetDefault();

            if (settings.Network == null)
                settings.Network = new NetworkSettings();

            if (settings.Output == null)
                settings.Output = new OutputSettings();

            if (settings.Logging == null)
                settings.Logging = new LoggingSettings();

            if (settings.Encoding == null)
                settings.Encoding = new EncodingSettings();

            if (settings.Output.Pdf == null)
                settings.Output.Pdf = new PdfSettings();

            // ポート番号の検証
            if (settings.Network.Port < 1024 || settings.Network.Port > 65535)
            {
                Console.WriteLine($"無効なポート番号: {settings.Network.Port}. デフォルト9100を使用します。");
                settings.Network.Port = 9100;
            }

            // ディレクトリの存在確認
            try
            {
                if (!Directory.Exists(settings.Output.OutputDirectory))
                {
                    Directory.CreateDirectory(settings.Output.OutputDirectory);
                }

                if (!Directory.Exists(settings.Logging.LogDirectory))
                {
                    Directory.CreateDirectory(settings.Logging.LogDirectory);
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine($"ディレクトリ作成エラー: {ex.Message}");
            }

            return settings;
        }
    }
}