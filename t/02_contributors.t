use v5.38;
use Test2::V0;
use Capture::Tiny qw[capture];
use Path::Tiny    qw[path tempdir];
use JSON::PP      qw[encode_json decode_json];
use blib;
use lib path(__FILE__)->parent->parent->child('lib')->canonpath;
use App::mii;

sub git (@args) {
    capture { system( 'git', @args ) };
}
subtest 'author name excludes noreply contributor' => sub {
    my $dir = tempdir();
    $dir->child('lib')->mkpath;
    $dir->child('lib/Foo.pm')->spew("package Foo; 1;\n");
    $dir->child('META.json')
        ->spew( encode_json( { name => 'Foo', version => '0.01', abstract => 'test', author => ['My Name'], license => ['perl_5'] } ) );
    my $cwd = path('.')->realpath;
    chdir $dir->canonpath;
    git( 'init', '-q' );
    git( 'add',  '.' );
    git( '-c',   'user.name=My Name', '-c', 'user.email=00000+blah@users.noreply.github.com', 'commit', '-q', '-m', 'initial' );
    git( '-c',   'user.name=Someone Else', '-c', 'user.email=someone@example.com', 'commit', '-q', '--allow-empty', '-m', 'another' );
    chdir $cwd->canonpath;
    my $mii = App::mii->new( path => $dir->canonpath );
    $mii->spew_meta;
    my $contributors = decode_json( $dir->child('META.json')->slurp )->{x_contributors};
    is $contributors, ['Someone Else <someone@example.com>'], 'only non-author contributors listed';
};
subtest 'author email excludes matching contributor' => sub {
    my $dir = tempdir();
    $dir->child('lib')->mkpath;
    $dir->child('lib/Foo.pm')->spew("package Foo; 1;\n");
    $dir->child('META.json')
        ->spew(
        encode_json( { name => 'Foo', version => '0.01', abstract => 'test', author => ['My Name <me@example.com>'], license => ['perl_5'] } ) );
    my $cwd = path('.')->realpath;
    chdir $dir->canonpath;
    git( 'init', '-q' );
    git( 'add',  '.' );
    git( '-c',   'user.name=My Name', '-c', 'user.email=me@example.com', 'commit', '-q', '-m', 'initial' );
    git( '-c',   'user.name=Someone Else', '-c', 'user.email=someone@example.com', 'commit', '-q', '--allow-empty', '-m', 'another' );
    chdir $cwd->canonpath;
    my $mii = App::mii->new( path => $dir->canonpath );
    $mii->spew_meta;
    my $contributors = decode_json( $dir->child('META.json')->slurp )->{x_contributors};
    is $contributors, ['Someone Else <someone@example.com>'], 'author by email excluded';
};
done_testing;
