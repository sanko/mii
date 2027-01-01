use v5.38;
use Test2::V0 '!subtest';
use Test2::Util::Importer 'Test2::Tools::Subtest' => ( subtest_streamed => { -as => 'subtest' } );
use Capture::Tiny qw[capture];
use File::Spec    qw[];
use Path::Tiny    qw[path tempdir];
use lib path(__FILE__)->parent->parent->child('lib')->canonpath;
use App::mii;
use JSON::PP qw[decode_json];
$|++;
diag 'App::mii ' . $App::mii::VERSION;
my $root   = path(__FILE__)->parent->parent->realpath;
my $lib    = $root->child('lib')->canonpath;
my $mii_pl = $root->child( 'script', 'mii.pl' )->realpath;
my $cwd    = path('.')->realpath;

sub run_mii ( $dir, @args ) {
    diag qq[working in $dir];
    chdir $dir->canonpath;
    open my $saved_in, '<&', \*STDIN             or die "Cannot dup STDIN: $!";
    open STDIN,        '<',  File::Spec->devnull or die "Cannot open devnull: $!";
    my ( $stdout, $stderr, $errno ) = capture {
        system( $^X, '-I' . $lib, $mii_pl, @args )
    };
    open STDIN, '<&', $saved_in or die "Cannot restore STDIN: $!";
    chdir $cwd->canonpath;
    ( $stdout, $stderr, $errno );
}
subtest live => sub {
    ok $mii_pl->is_file, 'found mii.pl';
    subtest '$ mii' => sub {
        my ( $stdout, $stderr, $exit ) = run_mii tempdir;
        is $exit, 0, 'exit ok';
        like $stdout, qr[Usage], 'usage';
    };
    subtest '$ mii help' => sub {
        my ( $stdout, $stderr, $exit ) = run_mii tempdir, 'help';
        is $exit, 0, 'exit ok';
        like $stdout, qr[Usage], 'usage';
    };
    subtest '$ mii mint' => sub {
        my $outdir = tempdir();
        my ( $stdout, $stderr, $exit ) = run_mii $outdir, 'mint';
        is $exit, 0, 'exit ok';
        ok $outdir->child('META.json')->is_file, 'META.json created from cwd name';
    };
    subtest '$ mii mint Acme::Anvil --author=John Smith' => sub {
        my $outdir = tempdir();
        my ( $stdout, $stderr, $exit ) = run_mii $outdir, qw[mint Acme::Anvil], '--author=John Smith';
        is $exit, 0, 'exit ok';
        diag $stdout if $stdout;
        diag $stderr if $stderr;
        subtest files => sub {
            my $dist = $outdir->child('Acme-Anvil');
            ok $dist->child('META.json')->is_file, 'META.json';
            is decode_json( $dist->child('META.json')->slurp )->{author}, ['John Smith'], 'author honored';
            ok $dist->child('META.yml')->is_file, 'META.yml';
            subtest LICENSE => sub {
                ok $dist->child('LICENSE')->is_file, 'LICENSE';
                like $dist->child('LICENSE')->slurp, qr[The Artistic License 2.0], 'Artistic License 2.0';
            };
            ok $dist->child('Build.PL')->is_file,      'Build.PL';
            ok $dist->child('.clang-format')->is_file, '.clang-format';
            like $dist->child('MANIFEST')->slurp, qr[^lib/Acme/Anvil\.pm$]m, 'MANIFEST lists generated modules';
        }
    };
    subtest '$ mii mint Acme::Anvil --author=John Smith --license=perl_5 --license=artistic_2' => sub {
        my $outdir = tempdir();
        my ( $stdout, $stderr, $exit ) = run_mii $outdir, qw[mint Acme::Anvil], '--author=John Smith', '--license=perl_5', '--license=artistic_2';
        is $exit, 0, 'exit ok';
        diag $stdout if $stdout;
        diag $stderr if $stderr;
        subtest files => sub {
            my $dist = $outdir->child('Acme-Anvil');
            ok $dist->child('META.json')->is_file, 'META.json';
            is decode_json( $dist->child('META.json')->slurp )->{license}, [qw[perl_5 artistic_2]], 'licenses accumulated';
            ok $dist->child('META.yml')->is_file, 'META.yml';
            subtest LICENSE => sub {
                my $license = $dist->child('LICENSE');
                ok $license->is_file, 'LICENSE';
                like $license->slurp, qr[The Artistic License 2.0],                      'Artistic License 2.0';
                like $license->slurp, qr[same terms as the Perl 5 programming language], 'Perl 5 license';
            };
            ok $dist->child('Build.PL')->is_file, 'Build.PL';
        }
    };
    {
        my $outdir = tempdir();
        subtest '$ mii mint Acme::Anvil --license=perl_5 --author=John Smith' => sub {
            my ( $stdout, $stderr, $exit ) = run_mii $outdir, qw[mint Acme::Anvil --license=perl_5], '--author=John Smith';
            is $exit, 0, 'exit ok';
            diag $stdout if $stdout;
            diag $stderr if $stderr;
            like $outdir->child( 'Acme-Anvil', 'LICENSE' )->slurp, qr[same terms as the Perl 5 programming language], 'proper license file';
            ( $stdout, $stderr, $exit ) = run_mii $outdir->child('Acme-Anvil'), qw[dist];
            is $exit, 0, 'dist ok';
            ( $stdout, $stderr, $exit ) = run_mii $outdir->child('Acme-Anvil'), qw[list];
            is $exit, 0, 'list ok';
            like $stdout, qr[lib/Acme/Anvil\.pm], 'list shows module';
        };
        subtest '$ mii test' => sub {
            my ( $stdout, $stderr, $exit ) = run_mii $outdir->child('Acme-Anvil'), qw[test];
            is $exit, 0, 'exit ok';
            diag $stdout if $stdout;
            diag $stderr if $stderr;
            like $stdout, qr[Result: PASS], 'tests pass';
        };
        subtest '$ mii dist' => sub {
            my ( $stdout, $stderr, $exit ) = run_mii $outdir->child('Acme-Anvil'), qw[dist];
            is $exit, 0, 'exit ok';
            diag $stderr if $stderr;
            ok $outdir->child( 'Acme-Anvil', 'Acme-Anvil-v0.0.1.tar.gz' )->is_file, '.tar.gz';
        };
    }
    subtest '$ mii mint Acme::Auto --github_actions=1' => sub {
        my $outdir = tempdir();
        my $eg     = $outdir->child( 'eg', '.github', 'workflows' );
        $eg->mkpath;
        $eg->child('ci.yml')->spew("name: mock ci\n");
        my ( $stdout, $stderr, $exit ) = run_mii $outdir,
            qw[mint Acme::Auto --github_actions=1 --version=v0.0.2 --description=Automatic --license=mit];
        is $exit, 0, 'exit ok';
        diag $stdout if $stdout;
        diag $stderr if $stderr;
        my $dist_dir = $outdir->child('Acme-Auto');
        ok $dist_dir->is_dir,                                            'dist dir created';
        ok $dist_dir->child( '.github', 'workflows', 'ci.yml' )->exists, 'workflow generated';
        like $dist_dir->child( '.github', 'workflows', 'ci.yml' )->slurp, qr[name: CI Matrix], 'plugin workflow used';
        ok $dist_dir->child( '.github', 'FUNDING.yml' )->exists, 'funding generated';
        is decode_json( $dist_dir->child('META.json')->slurp )->{x_plugins}, ['GitHubActions'], 'plugin registered';
    };
    subtest 'mint from existing META.json' => sub {
        my $outdir   = tempdir();
        my $dist_dir = $outdir->child('Acme-Existing');
        $dist_dir->mkpath;
        my $meta = {
            name        => 'Acme-Existing',
            version     => 'v1.2.3',
            description => 'Existing Description',
            license     => ['artistic_2'],
            author      => ['Me <me@example.com>']
        };
        $dist_dir->child('META.json')->spew( JSON::PP->new->pretty->encode($meta) );
        my ( $stdout, $stderr, $exit ) = run_mii $dist_dir, qw[mint];
        is $exit, 0, 'exit ok';
        diag $stdout if $stdout;
        diag $stderr if $stderr;
        ok $dist_dir->child('lib/Acme/Existing.pm')->is_file, 'minted in place';
        like $dist_dir->child('META.json')->slurp, qr[Acme-Existing], 'metadata retained';
    };
};
done_testing;
