defmodule TeltonikaCodec.AVL do
  @moduledoc false

  # Shared AVL record parsing logic used by all codecs.
  #
  # The GPS element is identical across Codec 8, 8E, and 16:
  #
  #   <<timestamp::64, priority::8, lng::32-signed, lat::32-signed,
  #     altitude::16, angle::16, satellites::8, speed::16>>
  #
  # What differs is the I/O element format that follows.

  @spec parse_gps(binary()) :: {:ok, map(), binary()} | {:error, atom()}
  def parse_gps(
        <<timestamp_ms::64, priority::8, lng_raw::32-signed, lat_raw::32-signed, altitude::16,
          angle::16, satellites::8, speed::16, rest::binary>>
      ) do
    record = %{
      altitude: altitude,
      heading: angle,
      latitude: lat_raw / 10_000_000,
      longitude: lng_raw / 10_000_000,
      priority: decode_priority(priority),
      satellites: satellites,
      speed: speed,
      timestamp: DateTime.from_unix!(timestamp_ms, :millisecond)
    }

    {:ok, record, rest}
  end

  def parse_gps(_), do: {:error, :truncated_record}

  defp decode_priority(0), do: :low
  defp decode_priority(1), do: :high
  defp decode_priority(2), do: :panic
  defp decode_priority(_), do: :low
end
