// BulmaJS (bulma.js) already toggles .is-active on .navbar-burger and .navbar-menu.
// Close the navbar burger and menu when clicking outside the burger.
$(document).click(function(event) {
    if(!$(event.target).closest('.navbar-burger').length) {
        if($('.navbar-burger').is(":visible")) {
            $('.navbar-burger').removeClass('is-active');
            $('.navbar-menu').removeClass('is-active');
        }
    }
});
