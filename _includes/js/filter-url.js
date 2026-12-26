/* same rule as _plugins/clean_urls.rb */
function filterUrl(field, value) {
    var base = {{ "/browse" | relative_url | jsonify }};
    var dirs = { subject: "subject", genre: "genre", publisher: "publisher", creator: "creator", display_template: "display" };
    if (!dirs[field]) return base + "?filter=" + encodeURIComponent(field + ":" + value);
    var slug = value.trim().replace(/ -- /g, "--").replace(/[?#]/g, "").replace(/[ \/]/g, "-").replace(/\.+$/, "");
    return base + "/" + dirs[field] + "/" + encodeURIComponent(slug);
}
