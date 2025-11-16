defmodule WaffleTest.Actions.Download do
  use ExUnit.Case, async: false
  import Mock

  defmodule DummyDefinition do
    use Waffle.Actions.Download
    use Waffle.Definition.Storage

    def __versions, do: [:original, :thumb, :skipped]
    def transform(:skipped, _), do: :skip
    def transform(_, _), do: :noaction
    def __storage, do: Waffle.Storage.S3
  end

  test "handles nil file" do
    assert {:error, :no_file} == DummyDefinition.download(nil)
    assert {:error, :no_file} == DummyDefinition.download(nil, :thumb)
    assert {:error, :no_file} == DummyDefinition.download({nil, :scope}, :thumb)
  end

  test "handles skipped versions" do
    assert {:error, :no_file} == DummyDefinition.download("file.png", :skipped)
  end

  test_with_mock "delegates download to the storage engine", Waffle.Storage.S3,
    [download: fn(DummyDefinition, :original, {%{file_name: "file.png"}, nil}) -> {:ok, "binary", "image/png"} end] do
    assert DummyDefinition.download("file.png") == {:ok, "binary", "image/png"}
  end

  test_with_mock "optional atom as a second argument specifies the version", Waffle.Storage.S3,
    [download: fn(DummyDefinition, :thumb, {%{file_name: "file.png"}, nil}) -> {:ok, "binary", "image/jpeg"} end] do
    assert DummyDefinition.download("file.png", :thumb) == {:ok, "binary", "image/jpeg"}
  end

  test_with_mock "optional tuple for file including scope", Waffle.Storage.S3,
    [download: fn(DummyDefinition, :original, {%{file_name: "file.png"}, :scope}) -> {:ok, "binary", "image/png"} end] do
    assert DummyDefinition.download({"file.png", :scope}) == {:ok, "binary", "image/png"}
  end

  test_with_mock "handles errors from storage", Waffle.Storage.S3,
    [download: fn(DummyDefinition, :original, {%{file_name: "missing.png"}, nil}) -> {:error, :enoent} end] do
    assert DummyDefinition.download("missing.png") == {:error, :enoent}
  end
end
