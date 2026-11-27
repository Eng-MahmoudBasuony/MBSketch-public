# Export interface

Export opens a responsive format chooser with project title, actual output dimensions (board size × 2), 30 fps and the existing export frame count divided by 30, including the terminal hold. MP4 is the default for opaque projects when available; transparent projects prefer ProRes, falling back to PNG. Disabled cards explain platform or alpha restrictions. PNG is explicitly described as a silent frame archive.

ExportChoiceCubit owns immutable selection and prevents unavailable format selection. The existing renderer, encoders, cancellation and post-render save dialog are unchanged. Progress at 100% switches to indeterminate finalization until the encoder/archive actually returns, rather than suggesting the saved file is already complete.

English/Arabic narrow-dialog tests exercise transparency restrictions and the returned format. Existing export tests cover the encoder paths. No estimated file sizes or adjustable settings are displayed unless supported by the actual export pipeline.
