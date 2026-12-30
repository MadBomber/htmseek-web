# htmseek-web

Websites as a source for [HTMseek](https://github.com/MadBomber/htmseek), a Rails application that reads documents into an [HTM](https://github.com/MadBomber/htm) memory and lets you search them.

With this plugin a collection can have a website as a source. You give a starting address, such as `https://example.org/blog/`. That page and those below it are read:

- those that the site's sitemap names, or, where it has none, those that its links lead to;
- as `robots.txt` allows, with a wait between two requests;
- as text, without menus and whatever else is around it, with the page's title, date and author.

Pages that only fill when their scripts run, pages with hardly any words, pages that only lead to other pages and pages that ask not to be indexed are not taken, and the reading says why. It is meant for blogs and static sites. How to attach a website, and what to be careful with, is in HTMseek's manual, under *Sources*.

## Which HTMseek

HTMseek is an application and no gem, so this gem cannot name it as a dependency. Version 0.1.0 is built against HTMseek's branch `develop` as of 2026-12-30, the state in which the plugins became gems. It uses only what HTMseek's guide lists as public (`docs/writing-plugins/api.md` there), and `test/names_test.rb` holds it to that.

It needs Ruby 4.1 or later, as HTMseek does, and Nokogiri.

## Installing

HTMseek's own `Gemfile` names this gem, in its group `plugins`. So an installation of HTMseek has it after

```sh
bundle install
```

and there is nothing else to do: **Plugins** in HTMseek lists *Websites*, and **Sources** offers it.

The gem is not released on rubygems.org. Bundler fetches it from this repository.

To run HTMseek without it, name the plugins you do want in `HTMSEEK_PLUGINS`. HTMseek's manual says how, under *Managing > Plugins*.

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

`HTMSEEK_PLUGINS` lists everything that is loaded, so add the other plugins you want, each by the name of its gem: `plugins:htmseek-files:../htmseek-web`.

### Tests

The tests run inside HTMseek, with HTMseek's gems, as they use its contracts (`Htmseek::Contracts`). `HTMSEEK_APP` names the checkout. Without it, `../htmseek` is taken.

```sh
HTMSEEK_APP=../htmseek rake test       # this plugin's own tests; no database is needed
HTMSEEK_APP=../htmseek rake test:set   # HTMseek's tests with this folder as its only real plugin, and the above
HTMSEEK_APP=../htmseek rake rubocop    # HTMseek's RuboCop, in its style
```

`rake test:set` needs HTMseek's test database. Set it up once, as HTMseek's README says, with a service name of your own so that no real data is touched:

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

CI checks HTMseek out at `develop` beside this repository and runs the three tasks, the second without HTMseek's tests in a browser (`HTMSEEK_BROWSER_TESTS=no`): its Graph tab needs WebGL, which the runner does not have.

## Licence

MIT, see [LICENSE](LICENSE).
