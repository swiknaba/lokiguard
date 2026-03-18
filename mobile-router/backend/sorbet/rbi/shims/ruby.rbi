# typed: true

module Kernel
  sig do
    params(
      command: T.untyped,
      exception: T::Boolean,
      opts: T.untyped
    ).returns(T.nilable(T::Boolean))
  end
  def system(*command, exception: false, **opts); end
end
