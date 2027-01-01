use v5.38;
use Test2::V0;
use Path::Tiny qw[path tempdir];
use JSON::PP   qw[encode_json];
use blib;
use lib path(__FILE__)->parent->parent->child('lib')->canonpath;
use App::mii;

sub write_meta ($dir) {
    $dir->child('META.json')->spew_raw(
        encode_json(
            {   name        => 'Foo',
                version     => '0.01',
                abstract    => 'test',
                author      => ['Me <me@example.com>'],
                license     => ['artistic_2'],
                'meta-spec' => { version => 2, url => 'https://metacpan.org/pod/CPAN::Meta::Spec' }
            }
        )
    );
}
subtest 'existing LICENSE copyright dates are retained' => sub {
    my $dir = tempdir();
    $dir->child('lib')->mkpath;
    my $license_text = "This software is Copyright (c) 2018-2020, 2022 by Me <me\@example.com>.\n\n" .
        "This is free software, licensed under:\n\n  The Artistic License 2.0 (GPL Compatible)\n";
    $dir->child('LICENSE')->spew_raw($license_text);
    write_meta($dir);
    my $mii = App::mii->new( path => $dir->canonpath );
    $mii->spew_license;
    $mii->spew_package('Foo');
    is $dir->child('LICENSE')->slurp_raw, $license_text, 'LICENSE not overwritten';
    my @licenses = $mii->license;
    is $licenses[0]->year, '2018-2020, 2022', 'copyright years read from existing LICENSE';
    like $dir->child('lib/Foo.pm')->slurp_utf8, qr[Copyright \(c\) 2018-2020, 2022 by Me], 'module POD retains years';
};
subtest 'missing LICENSE is generated with current year' => sub {
    my $dir = tempdir();
    write_meta($dir);
    my $mii = App::mii->new( path => $dir->canonpath );
    $mii->spew_license;
    like $dir->child('LICENSE')->slurp_raw, qr[This software is Copyright \(c\) \d{4} by Me], 'LICENSE generated';
    like $dir->child('LICENSE')->slurp_raw, qr[The Artistic License 2.0],                     'license fulltext included';
};
done_testing;
