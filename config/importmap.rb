# config/importmap.rb
pin "application", preload: true
pin "battle"
pin "lobby"
pin "@hotwired/turbo-rails", to: "turbo.min.js", preload: true