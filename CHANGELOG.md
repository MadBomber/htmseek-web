# Changelog

## 0.4.0 (not released)

- The number follows HTMseek's: a plugin has the first two numbers of the HTMseek it is made for, 0.4, which HTMseek has from the htm gem that it is built on. HTMseek does not start with a plugin of another 0.x. The third number is the plugin's own. There was no 0.1.0 to 0.3.x of this gem.
- The web plugin of HTMseek as a gem of its own. Until now it was the folder `plugins/web` of the application; its history is kept here.
- What it does is unchanged: the pages of one website, found by its sitemap or by following its links, read as text.
- `Htmseek::Web::VERSION`.
- `test/names_test.rb`: the plugin and its tests name nothing of the application that is not public.
- For those who have the plugin from before: with the new number, each source asks once more, at its next reading, for what it could not take before.
- `docs/manual.md`: what the plugin adds to HTMseek, for those who use it. It is in the package.
- `test/installed/`: the tests of HTMseek with this plugin installed, which were in HTMseek (`test/plugins/installed/web`). They are skipped when the plugin is tested on its own.
- The facet `author` is now `authors`, labelled *Authors*: the key that `htmseek-authors` has for the same people. With both installed a person was two points of the Graph tab, one for each key; now it is one. The list *Authors* beside the results is there where `htmseek-authors` is not installed; where it is, its People panel has them. A search that was saved with `facet.author.<name>` is now `facet.authors.<name>`.
