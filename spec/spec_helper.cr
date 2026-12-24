require "spec"
require "file_utils"
require "../src/maildir.cr"

# Track temp maildirs so we can clean them all up after the suite runs.
TEMP_MAILDIRS = [] of String

# A serializer that records how often it flushed a message to disk.
class CountingSerializer < Maildir::Serializer::Base
  getter syncs = 0

  protected def sync(file : File) : Nil
    @syncs += 1
    super
  end
end

# A serializer that records the paths it wrote to, and the files' permissions.
class PathRecordingSerializer < Maildir::Serializer::Base
  getter paths = [] of String
  getter modes = [] of Int16 | Int32 | UInt32

  def dump(data, path)
    @paths << path
    super.tap { @modes << File.info(path).permissions.value }
  end
end

# A serializer that runs a block after each write, standing in for another
# process acting at that moment.
class CallbackSerializer < Maildir::Serializer::Base
  def initialize(&@callback : -> Maildir::Message | String | Bool)
  end

  def dump(data, path)
    super.tap { @callback.call }
  end
end

# Create a fresh, isolated maildir in a unique temp directory.
def temp_maildir
  dir = File.join(Dir.tempdir, "maildir_test_#{Process.pid}_#{TEMP_MAILDIRS.size}")
  FileUtils.rm_rf(dir)
  TEMP_MAILDIRS << dir
  Maildir.new(dir)
end

Spec.after_suite do
  TEMP_MAILDIRS.each { |dir| FileUtils.rm_rf(dir) }
  # Reset the global settings in case a spec changed them.
  Maildir.serializer = Maildir::Serializer::Base.new
  Maildir.fsync = true
end
