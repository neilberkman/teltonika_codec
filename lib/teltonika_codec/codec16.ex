defmodule TeltonikaCodec.Codec16 do
  @moduledoc """
  Parser for Teltonika Codec 16 (ID `0x10`).

  Similar to Codec 8 but with 2-byte I/O element IDs and an additional
  Generation Type field indicating how the data was generated.

  ## Generation Types

  | Value | Meaning    |
  |-------|------------|
  | 0     | On Exit    |
  | 1     | On Entrance|
  | 2     | On Both    |
  | 3     | Reserved   |
  | 4     | Hysteresis |
  | 5     | On Change  |
  | 6     | Eventual   |
  | 7     | Periodical |

  ## I/O Element Layout

      <<event_io_id::16, generation_type::8, total_count::8,
        n1_count::8, ...1-byte values (2-byte IDs)...,
        n2_count::8, ...2-byte values (2-byte IDs)...,
        n4_count::8, ...4-byte values (2-byte IDs)...,
        n8_count::8, ...8-byte values (2-byte IDs)...>>
  """

  alias TeltonikaCodec.AVL

  @generation_types %{
    0 => :on_exit,
    1 => :on_entrance,
    2 => :on_both,
    3 => :reserved,
    4 => :hysteresis,
    5 => :on_change,
    6 => :eventual,
    7 => :periodical
  }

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

  defp parse_io_elements(<<event_io_id::16, generation_type::8, total_count::8, rest::binary>>) do
    with {:ok, elements_1b, rest} <- parse_io_group(rest, 1),
         {:ok, elements_2b, rest} <- parse_io_group(rest, 2),
         {:ok, elements_4b, rest} <- parse_io_group(rest, 4),
         {:ok, elements_8b, rest} <- parse_io_group(rest, 8) do
      io = %{
        elements_1b: elements_1b,
        elements_2b: elements_2b,
        elements_4b: elements_4b,
        elements_8b: elements_8b,
        event_io_id: event_io_id,
        generation_type: Map.get(@generation_types, generation_type, :unknown),
        total_count: total_count
      }

      {:ok, io, rest}
    end
  end

  defp parse_io_elements(_), do: {:error, :malformed_io_elements}

  defp parse_io_group(<<count::8, rest::binary>>, value_bytes) do
    parse_io_entries(rest, count, value_bytes, %{})
  end

  defp parse_io_group(_, _value_bytes), do: {:error, :malformed_io_group}

  defp parse_io_entries(rest, 0, _value_bytes, acc), do: {:ok, acc, rest}

  defp parse_io_entries(data, remaining, value_bytes, acc) do
    value_bits = value_bytes * 8

    case data do
      <<io_id::16, value::unsigned-size(value_bits), rest::binary>> ->
        parse_io_entries(rest, remaining - 1, value_bytes, Map.put(acc, io_id, value))

      _ ->
        {:error, :truncated_io_entry}
    end
  end
end
