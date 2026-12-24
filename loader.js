// Custom next/image loader for coollabsio/next-image-transformation.
// Adapted from LostXine's guide in exif-photo-blog issue #132.
//
// Unlike the original guide, the two URLs are NOT hard-coded here: they come
// from NEXT_PUBLIC_DOMAIN and NEXT_PUBLIC_IMAGE_OPTIMIZATION_API, which Next
// inlines at build time. Both must include the https:// scheme.
// Rebuild the image after changing either value.

export default function imageLoader({ src, width, quality }) {
  const isLocal = !src.startsWith('http');
  const query = new URLSearchParams();

  const imageOptimizationApi =
    process.env.NEXT_PUBLIC_IMAGE_OPTIMIZATION_API;
  const baseUrl = process.env.NEXT_PUBLIC_DOMAIN;

  const fullSrc = `${baseUrl}${src}`;

  if (width) query.set('width', width);
  if (quality) query.set('quality', quality);

  if (isLocal && process.env.NODE_ENV === 'development') {
    return src;
  }
  if (isLocal) {
    return `${imageOptimizationApi}/image/${fullSrc}?${query.toString()}`;
  }
  return `${imageOptimizationApi}/image/${src}?${query.toString()}`;
}
