# typed: true

module Kernel
  sig do
    params(
      env: T.untyped,
      argv0: T.untyped,
      args: T.untyped,
      options: T.untyped,
    ).returns(T.nilable(T::Boolean))
  end
  def system(env, argv0 = T.unsafe(nil), *args, **options); end
end
