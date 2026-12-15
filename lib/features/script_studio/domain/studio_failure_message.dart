String studioFailureMessage(Object error) {
  if (error is FormatException) {
    return switch (error.message) {
      'Invalid path' => 'Drawing rejected: invalid SVG path syntax. Saved drawings are unchanged.',
      'Path outside drawing' => 'Drawing rejected: a path is empty or outside the drawing area. Saved drawings are unchanged.',
      'Invalid color' => 'Drawing rejected: unsupported color. Use #RRGGBB or none. Saved drawings are unchanged.',
      'Invisible path' => 'Drawing rejected: a path has neither stroke nor fill. Saved drawings are unchanged.',
      'Empty drawing' || 'Drawing has no drawable strokes' =>
        'Drawing rejected: no drawable strokes. Saved drawings are unchanged.',
      'Drawing too complex' =>
        'Drawing rejected: too much vector data. Saved drawings are unchanged.',
      'Drawing has unsupported SVG features' => 'Drawing rejected: unsupported SVG features. Saved drawings are unchanged.',
      _ =>
        'The generated result was invalid. Your previous draft is unchanged.',
    };
  }
  return switch (error.toString().replaceFirst('Exception: ', '')) {
    'profileVisionRequired' => 'This AI connection cannot send multiple reference images. Your saved work is unchanged.',
    'codexMissing' => 'Install Codex on this device, then reconnect.',
    'chatgptRequired' => 'Sign in with ChatGPT',
    'limitsUnknown' => 'Could not verify account limits. Try reconnecting.',
    'limitReached' =>
      'Your Codex limit is reached. Saved work is still available.',
    'loginFailed' => 'Could not open sign-in. Try again.',
    'connectionLost' =>
      'Connection lost. Saved drafts are available; reconnect to continue.',
    'cancelled' => 'Stopped. Completed drafts are saved.',
    _ =>
      'Could not complete this step. Your saved work is unchanged. Try again.',
  };
}
