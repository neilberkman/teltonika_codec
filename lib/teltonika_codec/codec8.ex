defmodule TeltonikaCodec.Codec8 do
  @moduledoc """
  Parser for Teltonika Codec 8 (ID `0x08`).

  This is the original and most common Teltonika protocol. I/O element
  IDs and counts are 1 byte each, supporting up to 255 distinct AVL IDs.

  ## I/O Element Layout

      <<event_io_id::8, total_count::8,
        n1_count::8, ...1-byte values...,
        n2_count::8, ...2-byte values...,
        n4_count::8, ...4-byte values...,
        n8_count::8, ...8-byte values...>>
  """

  alias TeltonikaCodec.AVL

  @doc false
  @spec parse_data(binary()) :: TeltonikaCodec.parse_result()
  def parse_data(<<record_count::8, rest::binary>>) do
    case parse_records(rest, record_count, []) do
      {:ok, records, <<^record_count::8>>} ->
        {:ok, records}

      {:ok, _records, <<_other::8>>} ->
        {:error, :record_count_mismatch}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def parse_data(_), do: {:error, :malformed_data}

  defp parse_records(rest, 0, acc), do: {:ok, Enum.reverse(acc), rest}

  defp parse_records(data, remaining, acc) do
    with {:ok, record, rest} <- AVL.parse_gps(data),
         {:ok, io_elements, rest} <- parse_io_elements(rest) do
      parse_records(rest, remaining - 1, [Map.put(record, :io_elements, io_elements) | acc])
    end
  end

  defp parse_io_elements(<<event_io_id::8, total_count::8, rest::binary>>) do
    with {:ok, elements_1b, rest} <- parse_io_group(rest, 1, 1),
         {:ok, elements_2b, rest} <- parse_io_group(rest, 2, 1),
         {:ok, elements_4b, rest} <- parse_io_group(rest, 4, 1),
         {:ok, elements_8b, rest} <- parse_io_group(rest, 8, 1) do
      io = %{
        elements_1b: elements_1b,
        elements_2b: elements_2b,
        elements_4b: elements_4b,
        elements_8b: elements_8b,
        event_io_id: event_io_id,
        total_count: total_count
      }

      {:ok, io, rest}
    end
  end

  defp parse_io_elements(_), do: {:error, :malformed_io_elements}

  defp parse_io_group(<<count::8, rest::binary>>, value_bytes, id_bytes) do
    parse_io_entries(rest, count, value_bytes, id_bytes, %{})
  end

  defp parse_io_group(_, _value_bytes, _id_bytes), do: {:error, :malformed_io_group}

  defp parse_io_entries(rest, 0, _value_bytes, _id_bytes, acc), do: {:ok, acc, rest}

  defp parse_io_entries(data, remaining, value_bytes, id_bytes, acc) do
    id_bits = id_bytes * 8
    value_bits = value_bytes * 8

    case data do
      <<io_id::unsigned-size(id_bits), value::unsigned-size(value_bits), rest::binary>> ->
        parse_io_entries(rest, remaining - 1, value_bytes, id_bytes, Map.put(acc, io_id, value))

      _ ->
        {:error, :truncated_io_entry}
    end
  end
end
