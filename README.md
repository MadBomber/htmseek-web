# htmseek-web

**This gem is a plugin for [HTMseek](https://github.com/MadBomber/htmseek)**, a Rails application that reads documents into an [HTM](https://github.com/MadBomber/htm) memory and lets you search them. It adds websites as a source.

With this plugin a collection can have a website as a source. You give a starting address, such as `https://example.org/blog/`. That page and those below it are read:

- those that the site's sitemap names, or, where it has none, those that its links lead to;
- as `robots.txt` allows, with a wait between two requests;
- as text, without menus and whatever else is around it, with the page's title, date and author.

Pages that only fill when their scripts run, pages with hardly any words, pages that only lead to other pages and pages that ask not to be indexed are not taken, and the reading says why. It is meant for blogs and static sites. How to attach a website, and what to be careful with, is in HTMseek's manual, under *Sources*.

What you see of it in HTMseek, field by field, with every limit and every refusal, is in [the manual of this plugin](docs/manual.md).

## Which HTMseek

HTMseek is an application and no gem, so this gem cannot name it as a dependency. Its version says which: the first two numbers are HTMseek's, so 0.4.x is for HTMseek 0.4, and HTMseek does not start with a plugin of another 0.x. The third number is this gem's own. Version 0.4.0 is built against HTMseek 0.4.0 on htm 0.4.1. It uses only what HTMseek's guide lists as public (`docs/writing-plugins/api.md` there), and `test/names_test.rb` holds it to that.

It needs Ruby 4.1 or later, as HTMseek does, and Nokogiri.

## Installing

HTMseek's own `Gemfile` names this gem, in its group `plugins`. So an installation of HTMseek has it after

```sh
bundle install
```

and there is nothing else to do: **Plugins** in HTMseek lists *Websites*, and **Sources** offers it.

The released versions are on [rubygems.org](https://rubygems.org/gems/htmseek-web), and [CHANGELOG.md](CHANGELOG.md) says what each brought. For one of them in place of this repository the line is `gem "htmseek-web", "~> 0.4.0"`.

To run HTMseek without it, say so: `HTMSEEK_PLUGINS=plugins:-web`. The word `plugins` stands for all that comes with HTMseek. Its manual has the rest, under *Managing > Plugins*.

## Settings

An administrator finds them in HTMseek under **Settings > Websites**. Each can be set for one source as well.

| Setting | Default | |
|---|---|---|
| New pages in one reading | 50 | The others come with the next readings |
| Pages looked at in one reading | 200 | |
| Links to follow from the start | 3 | Only where the site has no sitemap |
| Letters a page must have | 250 | Pages with fewer are not kept |
| Seconds between two requests | 2 | A longer wait in `robots.txt` counts |

## Working on it

Clone it beside a checkout of HTMseek, and have HTMseek take the plugin from your folder and not from its bundle:

```sh
git clone https://github.com/MadBomber/htmseek.git
git clone https://github.com/MadBomber/htmseek-web.git
cd htmseek
HTMSEEK_PLUGINS=plugins:../htmseek-web bin/dev
```

`plugins` stands for all that comes with HTMseek, its folder `plugins/` and the plugin gems of its bundle. A plugin in a folder is taken before the gem of the same name, so this is HTMseek as it is, with the websites from your folder.

### Tests

The tests run inside HTMseek, with HTMseek's gems, as they use its contracts (`Htmseek::Contracts`). They are HTMseek's own tasks, run in its folder and given this one:

```sh
cd ../htmseek
bin/rails "htmseek:test:plugin[../htmseek-web]"                   # this plugin's own tests; no database is needed
bin/rails "htmseek:test:source[web,../htmseek-web]"               # HTMseek's tests with this folder as its only real plugin, and the above
bin/rubocop --config ../htmseek-web/.rubocop.yml ../htmseek-web   # HTMseek's RuboCop, in its style
```

In the owner's workspace the same three are `asgard test_check`, `asgard set_check` and `asgard rubocop_check`, run in this folder; `HTMSEEK_APP` names the checkout of HTMseek for them, and without it `../htmseek` is taken. They are in `.loki`, which belongs to that workspace and needs its shared task files, so it does nothing elsewhere. There is no Rakefile.

The second needs HTMseek's test database. Set it up once, as HTMseek's README says, with a service name of your own so that no real data is touched:

```sh
cd ../htmseek
export HTMSEEK_SERVICE_NAME=htmseekweb
RAILS_ENV=test bin/rails db:test:prepare htmseek:database
```

One file by itself:

```sh
cd ../htmseek
bundle exec ruby -Ilib ../htmseek-web/test/address_test.rb
```

No test asks the network: WebMock answers for `example.org`.

The tests of HTMseek with this plugin installed, such as what a second reading does with what was changed or taken away, are in `test/installed/`, and the set runs them. Each file there begins with a guard: in a run of this plugin's own tests it is one skipped test, which says so, and it asks for no database.

CI checks HTMseek out at `develop` beside this repository and runs the same three commands, the second without HTMseek's tests in a browser (`HTMSEEK_BROWSER_TESTS=no`): they test nothing of this plugin, and a runner without a graphics card is slow to draw the Graph tab. It runs for every pull request and every push to `main`, once a week, and when it is started by hand, then against any branch of HTMseek (`htmseek_ref`).

## Changing it

HTMseek's `Gemfile.lock` names one revision of this gem; `main` may be ahead of it. A change that needs a change of HTMseek too is proved by starting CI by hand against HTMseek's branch, and is merged here first. HTMseek's manual says how, under *Writing a plugin > The gem*.

Raise `Htmseek::Web::VERSION` when a change lets the plugin read pages that it refused before: only another version number makes the sources ask for those again, one request for each. A new revision with the same number does not.

## Releasing

A release is `asgard release` in the owner's workspace, on `main`: every quality gate, the package in `pkg/`, the tag `v<version>`, and the push to rubygems.org.
HTMseek's manual has the whole procedure and what HTMseek's `Gemfile` does afterwards, under *Writing a plugin > The gem*.

## Licence

MIT, see [LICENSE](LICENSE).
