using Newtonsoft.Json;
using System;
using System.Collections.Generic;
using System.IO;

namespace generate.infrastructure.Services.Metadata
{
    /// <summary>
    /// Reads a metadata package, which is either a bare JSON array or an object whose single
    /// property (such as "DataSetYearVersionDetails") holds that array.
    /// </summary>
    internal static class MetadataJson
    {
        public const string DetailsProperty = "DataSetYearVersionDetails";
        public const string LayoutProperty = "DataSetYearVersionFSLayoutDetails";

        public static List<T> ReadList<T>(TextReader text, string wrapperProperty, string description)
        {
            using var reader = new JsonTextReader(text);
            var serializer = JsonSerializer.CreateDefault();

            if (!reader.Read())
            {
                throw new InvalidDataException($"The {description} is empty.");
            }

            if (reader.TokenType == JsonToken.StartObject)
            {
                while (reader.Read() && reader.TokenType == JsonToken.PropertyName)
                {
                    bool isWrapper = string.Equals((string)reader.Value, wrapperProperty, StringComparison.OrdinalIgnoreCase);
                    reader.Read();
                    if (isWrapper)
                    {
                        return serializer.Deserialize<List<T>>(reader) ?? new List<T>();
                    }
                    reader.Skip();
                }

                throw new InvalidDataException($"The {description} has no \"{wrapperProperty}\" list.");
            }

            return serializer.Deserialize<List<T>>(reader) ?? new List<T>();
        }
    }
}
