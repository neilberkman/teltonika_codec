defmodule TeltonikaCodec.Codec8Extended do
  @moduledoc """
  Parser for Teltonika Codec 8 Extended (ID `0x8E`).

  Extends Codec 8 with 2-byte I/O element IDs and counts, supporting
  up to 65535 distinct AVL IDs. Also adds variable-length (NX) I/O
  elements with per-element length descriptors.

  ## I/O Element Layout

      <<event_io_id::16, total_count::16,
        n1_count::16, ...1-byte values (2-byte IDs)...,
        n2_count::16, ...2-byte values (2-byte IDs)...,
        n4_count::16, ...4-byte values (2-byte IDs)...,
        n8_count::16, ...8-byte values (2-byte IDs)...,
        nx_count::16, ...variable-length values...>>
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

  defp parse_io_elements(<<event_io_id::16, total_count::16, rest::binary>>) do
    with {:ok, elements_1b, rest} <- parse_io_group(rest, 1),
         {:ok, elements_2b, rest} <- parse_io_group(rest, 2),
         {:ok, elements_4b, rest} <- parse_io_group(rest, 4),
         {:ok, elements_8b, rest} <- parse_io_group(rest, 8),
         {:ok, elements_nx, rest} <- parse_nx_group(rest) do
      io = %{
        elements_1b: elements_1b,
        elements_2b: elements_2b,
        elements_4b: elements_4b,
        elements_8b: elements_8b,
        elements_nx: elements_nx,
        event_io_id: event_io_id,
        total_count: total_count
      }

      {:ok, io, rest}
    end
  end

  defp parse_io_elements(_), do: {:error, :malformed_io_elements}

  defp parse_io_group(<<count::16, rest::binary>>, value_bytes) do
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

  # NX (variable-length) I/O elements: <<count::16, (id::16, length::16, value::binary-size(length))*>>
  defp parse_nx_group(<<count::16, rest::binary>>) do
    parse_nx_entries(rest, count, %{})
  end

  defp parse_nx_group(_), do: {:error, :malformed_nx_group}

  defp parse_nx_entries(rest, 0, acc), do: {:ok, acc, rest}

  defp parse_nx_entries(
         <<io_id::16, length::16, value::binary-size(length), rest::binary>>,
         remaining,
         acc
       ) do
    parse_nx_entries(rest, remaining - 1, Map.put(acc, io_id, value))
  end

  defp parse_nx_entries(_, _remaining, _acc), do: {:error, :truncated_nx_entry}
end
